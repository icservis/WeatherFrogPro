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
    /// What the app last highlighted, to tell it from a person's tap.
    @State private var highlighted: Place.ID?
    /// "My location" was chosen with no position yet, so what arrives is not the window's first place.
    @State private var isAwaitingHere = false

    init(services: AppServices) {
        self.services = services
        _weather = State(initialValue: services.makeWeatherModel())
    }

    var body: some View {
        @Bindable var window = window
        content
            .tint(Color(.leaf))
            // A phone-sized window has pages of its own for these.
            .sheet(isPresented: inWideWindow($window.isFinding)) {
                FindTownView(
                    places: services.places, towns: services.towns, start: weather.place?.coordinate
                ) { choose($0) }
                    .modifier(OwnAppearance(isPresented: true))
            }
            #if os(iOS)
            .sheet(isPresented: inWideWindow($window.isShowingSettings)) {
                SettingsSheet(services: services, weather: weather, window: window)
                    .modifier(OwnAppearance(isPresented: true))
            }
            #endif
            #if os(macOS)
            .onChange(of: isActive, initial: true) { services.windows.show(weather, isActive: isActive) }
            .onDisappear { services.windows.close(weather) }
            #endif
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
            .onAppear { window.hidesPlaces = hidesPlaces }
            .onChange(of: window.hidesPlaces) { hidesPlaces = window.hidesPlaces }
            .onChange(of: window.hasPlacesOpen, initial: true) { mark() }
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

    private var wanted: Place.ID? { services.launchPlaceID ?? placeID }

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
                    // The search and the settings go on in the other kind of window, these two are the phone's.
                    if old != isPhone { (window.isShowingMap, window.isShowingWarnings) = (false, false) }
                    #if DEBUG
                    if isPhone { window.openAsked() }
                    #endif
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
            GeometryReader { space in
                if pageLayout(in: space) == .phone { OpeningSky() } else { Color(.page).ignoresSafeArea() }
            }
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

    /// Set only by the wide window's own sheet: one that closes because the window got narrow says nothing.
    private func inWideWindow(_ isShown: Binding<Bool>) -> Binding<Bool> {
        Binding { isWide && isShown.wrappedValue } set: { if isWide { isShown.wrappedValue = $0 } }
    }

    @ViewBuilder private var wideContent: some View {
        #if DEBUG
        // `-showMap YES` for pictures, where a sheet cannot be seen.
        if UserDefaults.standard.bool(forKey: "showMap") {
            NavigationStack {
                MapPinView(places: services.places, towns: services.towns, start: weather.place?.coordinate) { _ in }
            }
        } else if let page = UserDefaults.standard.string(forKey: "showPage") {
            PictureOfPage(name: page, services: services, weather: weather, window: window)
        } else {
            main
        }
        #else
        main
        #endif
    }

    @ViewBuilder private var main: some View {
        if services.places.all.isEmpty {
            WelcomeView(window: window, location: services.location)
        } else {
            WideRoot(
                services: services, weather: weather, window: window, isSearchingHere: isSearchingHere,
                selection: $selection)
        }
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

    private var isSearchingHere: Bool { wantsHere && services.places.book.here == nil }

    /// Brings the weather to the front where the list and the weather do not both fit.
    private func showWeather() {
        window.page = .today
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
        if place?.id != old?.id { window.isShowingWarnings = false }
        guard let place else {
            if wantsHere { isAwaitingHere = true } else { selection = nil }
            return
        }
        placeID = place.id
        services.places.use(place)
        // The first place opens on the weather. Later the highlight follows, but a narrow screen
        // that stands on the list is not pushed away from it.
        let isFirst = old == place || (old == nil && !isAwaitingHere)
        isAwaitingHere = false
        if isFirst || selection != nil, selection != place.id {
            highlighted = place.id
            selection = place.id
        }
        if isFirst { showWeather() }
    }

    /// A town picked in the search.
    private func choose(_ place: Place) {
        services.launchPlaceID = nil
        services.places.use(place)
        placeID = place.id
        selection = place.id
        window.isFinding = false
        window.isShowingMap = false
        showWeather()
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
