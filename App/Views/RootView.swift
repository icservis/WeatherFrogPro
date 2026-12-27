import SwiftUI
import WeatherFrogKit

/// One window: the weather of a place, and the places to choose from.
struct RootView: View {
    let services: AppServices

    #if os(macOS)
    @Environment(\.appearsActive) private var isActive
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var weather: WeatherModel
    @State private var window = WindowState()
    @SceneStorage("place") private var placeID: String?
    /// Whether the list beside the page was closed, for a window that is wide enough for it.
    @SceneStorage("hidesPlaces") private var hidesPlaces = false
    /// The row the list highlights. Not the same as `placeID`: going back on a narrow screen clears it.
    @State private var selection: Place.ID?
    /// Not a phone's page. False until the size of the window is known.
    @State private var isWide = false
    /// The place of the last link. It wins over what the window remembers, which may arrive after the window has
    /// appeared, until another one is shown.
    @State private var linkedID: Place.ID?
    /// What the app last highlighted, to tell it from a person's tap.
    @State private var highlighted: Place.ID?

    init(services: AppServices) {
        self.services = services
        _weather = State(initialValue: services.makeWeatherModel())
    }

    var body: some View {
        @Bindable var window = window
        content
            .tint(Color(.leaf))
            // Every other window has the search among its places. A phone that lies on its side has no room for both.
            .sheet(isPresented: only(window.layout == .chart, $window.isFinding)) {
                FindTownView(
                    places: services.places, towns: services.towns, start: weather.place?.coordinate, window: window
                ) { choose($0) }
                    .modifier(OwnAppearance(isPresented: true))
            }
            #if os(iOS)
            // A phone-sized window has a page of its own for them.
            .sheet(isPresented: only(isWide, $window.isShowingSettings)) {
                SettingsSheet(services: services, weather: weather, window: window)
                    .modifier(OwnAppearance(isPresented: true))
            }
            #endif
            #if os(macOS)
            .onChange(of: isActive, initial: true) { services.windows.show(weather, isActive: isActive) }
            .onDisappear { services.windows.close(weather) }
            #endif
            .modifier(FollowsLinks(
                services: services, weather: weather, window: window, linkedID: $linkedID, open: openLinked))
            .focusedSceneValue(weather)
            .focusedSceneValue(window)
            .modifier(AttentionObserver { attention, isWake in
                attend(attention, isWake: isWake)
            })
            .onChange(of: shown, initial: true) { old, new in
                show(new, was: old)
            }
            .onChange(of: selection) {
                if let selection {
                    if selection != services.launchPlaceID { services.launchPlaceID = nil }
                    if selection != linkedID { linkedID = nil }
                    // First, or the page that comes would be built for the place before.
                    if let place = services.places.book.place(withID: selection) { weather.show(place) }
                    // Beside the page the list also marks the place that is already there, which chooses nothing.
                    if !window.hasPlacesOpen || selection != placeID { showWeather() }
                    placeID = selection
                    if selection == Place.hereID, selection != highlighted,
                       services.places.book.isHereOld(at: .now) {
                        services.location.ask()
                    }
                }
                highlighted = nil
            }
            #if DEBUG
            .task(id: services.places.isLoaded) {
                // Not before the first place, which shows its weather.
                guard services.places.isLoaded, (try? await Task.sleep(for: .seconds(0.3))) != nil else { return }
                window.openAsked(isPhone: !isWide)
            }
            #endif
            .onAppear { window.hidesPlaces = hidesPlaces }
            .onChange(of: window.hidesPlaces) { hidesPlaces = window.hidesPlaces }
            .onChange(of: window.hasPlacesOpen, initial: true) { mark() }
            // Without a place there is no list to stand on, whichever way it got empty.
            .onChange(of: isListGone, initial: true) {
                guard isListGone else { return }
                // There is no strip any more that could grow.
                window.strip = nil
                window.page = .today
            }
            .onChange(of: wantsHere, initial: true) {
                if wantsHere { services.location.refreshIfDue() }
            }
            .onChange(of: weather.state) {
                services.listWeather.refresh()
                if case .forecast(let forecast) = weather.state, let place = weather.place {
                    services.alerts.receive(forecast, for: place)
                }
            }
    }

    private var wanted: Place.ID? {
        linkedID.flatMap(services.places.book.place(withID:))?.id ?? services.launchPlaceID ?? placeID
    }

    private var wantsHere: Bool { services.places.isLoaded && wanted == Place.hereID }

    /// The window's own place, or a stand-in when that one is gone. `nil` until the places are read,
    /// so that the stand-in never replaces what the window remembers.
    private var shown: Place? {
        guard services.places.isLoaded else { return nil }
        // No stand-in while the current location has yet to be found.
        if wantsHere { return services.places.book.here?.place }
        return wanted.flatMap(services.places.book.place(withID:)) ?? services.places.fallback
    }

    @ViewBuilder private var content: some View {
        if services.places.isLoaded {
            GeometryReader { space in
                let layout = pageLayout(in: space)
                ZStack {
                    if isPhone(layout) {
                        PhoneRoot(
                            services: services, weather: weather, window: window,
                            isSearchingHere: isSearchingHere, isOnSide: layout == .chart,
                            selection: $selection, choose: choose)
                    } else if layout == .chart {
                        lying
                    } else {
                        wideContent
                    }
                }
                .onChange(of: layout == .phone, initial: true) { old, isPhone in
                    isWide = !isPhone
                    // The rest goes on in the other kind of window. The warnings have a page only on a phone.
                    if old != isPhone { window.isShowingWarnings = false }
                }
                .onChange(of: layout, initial: true) { old, new in
                    guard old == new || old == .phone || old == .chart else { return window.arrange(new) }
                    // A wide page that has only just come begins with its list, which does not slide in.
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { window.arrange(new) }
                }
            }
        } else {
            OpeningSky()
        }
    }

    /// A phone's page. On its side a phone keeps it and shows the chart alone, as long as there is one to show.
    private func isPhone(_ layout: PageLayout) -> Bool {
        guard layout == .chart, case .forecast = weather.state else { return layout == .phone }
        return !isSearchingHere && window.page != .places
    }

    /// With the bars, whose coming and going must not change the layout.
    private func pageLayout(in space: GeometryProxy) -> PageLayout {
        let insets = space.safeAreaInsets
        return PageLayout(
            width: space.size.width, height: space.size.height + insets.top + insets.bottom,
            hasLargeText: typeSize.isAccessibilitySize)
    }

    /// For a sheet of one kind of window: one that closes because the window became another says nothing.
    private func only(_ isHere: Bool, _ isShown: Binding<Bool>) -> Binding<Bool> {
        Binding { isHere && isShown.wrappedValue } set: { if isHere { isShown.wrappedValue = $0 } }
    }

    @ViewBuilder private var wideContent: some View {
        #if DEBUG
        if let page = UserDefaults.standard.string(forKey: "showPage") {
            PictureOfPage(name: page, services: services, weather: weather, window: window)
        } else {
            wideRoot
        }
        #else
        wideRoot
        #endif
    }

    private var wideRoot: some View {
        WideRoot(
            services: services, weather: weather, window: window,
            isSearchingHere: isSearchingHere || services.places.all.isEmpty, selection: $selection, choose: choose)
    }

    /// A phone on its side with nothing to draw a chart from, or with the list open.
    @ViewBuilder private var lying: some View {
        if services.places.all.isEmpty {
            WelcomeView(window: window, location: services.location)
        } else if window.page == .places {
            LyingPlaces(services: services, window: window, selection: $selection)
        } else {
            NavigationStack {
                if isSearchingHere {
                    MyLocationDetail(location: services.location, window: window)
                } else {
                    WeatherDetail(weather: weather, credit: services.credit)
                }
            }
        }
    }

    /// Only where the list takes the place of the page.
    private var isListGone: Bool {
        window.page == .places && (window.layout == .phone || window.layout == .chart)
            && services.places.isLoaded && services.places.all.isEmpty
    }

    private var isSearchingHere: Bool { wantsHere && services.places.book.here == nil }

    /// Brings the weather to the front where the list and the weather do not both fit.
    private func showWeather() {
        window.page = .today
        window.isShowingMap = false
    }

    /// A list that stands beside the page marks its place. One that comes over it marks none, because a row that is
    /// still highlighted could not be chosen.
    private func mark() {
        if window.hasPlacesOpen {
            guard selection == nil, let place = weather.place else { return }
            highlighted = place.id
            selection = place.id
        } else {
            selection = nil
        }
    }

    private func show(_ place: Place?, was old: Place?) {
        guard services.places.isLoaded else { return }
        weather.show(place)
        if place?.id != linkedID { linkedID = nil }
        if place?.id != old?.id { window.isShowingWarnings = false }
        guard let place else {
            if !wantsHere { selection = nil }
            return
        }
        placeID = place.id
        services.places.use(place)
        // The highlight follows. Whatever is open stays, also when this is the window's first place.
        if window.hasPlacesOpen || selection != nil, selection != place.id {
            highlighted = place.id
            selection = place.id
        }
    }

    /// A town picked in the search.
    private func choose(_ place: Place) {
        linkedID = nil
        services.launchPlaceID = nil
        services.places.use(place)
        placeID = place.id
        weather.show(place)
        selection = place.id
        window.isFinding = false
        window.isShowingMap = false
        showWeather()
    }

    /// Any app may send a link, so it must not bring up the system's question about the location.
    private func openLinked(_ place: Place) {
        if selection != place.id { highlighted = place.id }
        choose(place)
    }

    private func attend(_ attention: Attention, isWake: Bool) {
        guard attention != window.attention || isWake else { return }
        window.attention = attention
        weather.attend(attention)
        if attention == .front {
            services.places.reloadIfUnread()
            services.location.reviewPermission()
            Task { await services.alerts.review() }
            if wantsHere { services.location.refreshIfDue() }
            // Looking at a recent place counts as using it.
            if let place = weather.place { services.places.use(place) }
        }
        services.listWeather.refresh()
    }
}

/// The list alone, with a way back to the weather.
private struct LyingPlaces: View {
    let services: AppServices
    let window: WindowState
    @Binding var selection: Place.ID?

    /// Not the window's: the page that comes begins to watch before this one ends.
    @State private var id = UUID()

    var body: some View {
        NavigationStack {
            PlacesSidebar(
                places: services.places, listWeather: services.listWeather, credit: services.credit,
                window: window, windowID: id, selection: $selection)
                .environment(\.isPlaceListAlone, true)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { window.page = .today }
                    }
                }
        }
    }
}

#if DEBUG
/// `-showPage settings`, `about`, `licence` or `credits`, for pictures of what has a window or a sheet
/// of its own.
private struct PictureOfPage: View {
    let name: String
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState

    var body: some View {
        #if os(macOS)
        switch name {
        case "about": AboutView(credit: services.credit)
        case "licence": LicenceView()
        case "credits": CreditsView(credit: services.credit)
        default: SettingsView(services: services)
        }
        #else
        SettingsSheet(services: services, weather: weather, window: window)
            .onAppear { window.settingsStep = SettingsStep(rawValue: name) ?? .settings }
        #endif
    }
}
#endif
