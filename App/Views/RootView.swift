import SwiftUI
import WeatherFrogKit

/// One window: the weather of a place, and the places to choose from.
struct RootView: View {
    let services: AppServices

    #if os(macOS)
    @Environment(\.appearsActive) private var isActive
    #endif
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var colorScheme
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
            .modifier(UnderRoad(services: services, window: window))
            .modifier(ClearOfWindowButtons())
            .modifier(StandsFirst(window: window))
            .tint(Color(.leaf))
            #if os(iOS)
            // A phone-sized window has a page of its own for them.
            .sheet(isPresented: onlyWide($window.isShowingSettings)) {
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
                    if let place = services.places.book.place(withID: selection) { open(place) }
                    // Beside the page the list also marks the place that is already there, which chooses nothing.
                    // Nor does the next one that comes for a place that another window has removed end the road.
                    let isOnlyNext = window.isShowingRoad && selection == highlighted
                    if !isOnlyNext, !window.hasPlacesOpen || selection != placeID { window.showWeather() }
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
                window.openAsked(isPhone: !isWide || window.layout == .chart)
            }
            #endif
            .onAppear { window.hidesPlaces = hidesPlaces }
            .onChange(of: window.hidesPlaces) { hidesPlaces = window.hidesPlaces }
            .onChange(of: window.hasPlacesOpen, initial: true) { mark() }
            // Without a place there is no list to stand on, whichever way it got empty, once none can come back.
            .onChange(of: isListGone, initial: true) {
                guard isListGone else { return }
                // There is no strip any more that could grow.
                window.strip = nil
                window.page = .today
            }
            .onChange(of: wantsHere, initial: true) {
                if wantsHere { services.location.refreshIfDue() }
            }
            // At launch the window may come to the front before the places are read.
            .onChange(of: services.places.isLoaded) { services.location.reviewPermission() }
            .task(id: colorScheme) { await SkyStock.shared.prepareSuns(isDark: colorScheme == .dark) }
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
                let hasPhonePage = isPhone(layout)
                ZStack {
                    if hasPhonePage {
                        PhoneRoot(
                            services: services, weather: weather, window: window,
                            isSearchingHere: isSearchingHere, isOnSide: layout == .chart,
                            selection: $selection, choose: choose)
                            .zIndex(1)
                            .transition(.opacity)
                    } else {
                        Group { if layout == .chart { wideRoot } else { wideContent } }
                            .transition(Beneath())
                    }
                }
                // Between the chart of a phone on its side and what stands there without one, not while it is turned.
                .animation(layout == .chart && window.layout == .chart ? .coverFades : nil, value: hasPhonePage)
                .onChange(of: layout == .phone, initial: true) { old, isPhone in
                    // The settings change over from the system's sheet to one of ours or back, and none slides past
                    // the other.
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) { isWide = !isPhone }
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

    /// A phone's page. On its side a phone keeps it and shows the chart alone, as long as there is one to show and
    /// nothing is open beside it or over it. All the rest is a wide window's.
    private func isPhone(_ layout: PageLayout) -> Bool {
        guard layout == .chart, case .forecast = weather.state else { return layout == .phone }
        return !isSearchingHere && window.page != .places && !window.isFinding && !window.isShowingMap
    }

    /// With the bars, whose coming and going must not change the layout.
    private func pageLayout(in space: GeometryProxy) -> PageLayout {
        let insets = space.safeAreaInsets
        return PageLayout(
            width: space.size.width, height: space.size.height + insets.top + insets.bottom,
            hasLargeText: typeSize.isAccessibilitySize)
            .arranged(hasPlaces: services.places.hasPage(in: window))
    }

    /// For a sheet of a wide window: one that closes because the window became a phone's says nothing. By then the
    /// window is no longer what it was when the sheet was made, so that is asked anew.
    private func onlyWide(_ isShown: Binding<Bool>) -> Binding<Bool> {
        let isHere = isWide
        return Binding { isHere && isShown.wrappedValue } set: { if isWide { isShown.wrappedValue = $0 } }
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

    /// Only where the list takes the place of the page.
    private var isListGone: Bool {
        window.page == .places && window.layout == .phone
            && services.places.isLoaded && !services.places.hasPage(in: window)
    }

    private var isSearchingHere: Bool { wantsHere && services.places.book.here == nil }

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
        open(place)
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

    /// On a phone the strip in the list grows into the page, so that begins with the weather of the strip. Everywhere
    /// else the words of the place before go first, or both could be read at once.
    private func open(_ place: Place?) {
        let isFromList = window.layout == .phone && window.page == .places && !window.isShowingMap
            && !window.isShowingRoad
        weather.show(place, known: isFromList ? place.flatMap(services.listWeather.forecast) : nil)
    }

    /// A town picked in the search.
    private func choose(_ place: Place) {
        linkedID = nil
        services.launchPlaceID = nil
        services.places.use(place)
        placeID = place.id
        // The page that waits for its weather must not go on with the sky of the place before.
        if place.id != weather.place?.id { window.lastSky = nil }
        open(place)
        selection = place.id
        window.isFinding = false
        window.isShowingMap = false
        window.showWeather()
    }

    /// Any app may send a link, so it must not bring up the system's question about the location.
    private func openLinked(_ place: Place) {
        if selection != place.id { highlighted = place.id }
        choose(place)
    }

    private func attend(_ attention: Attention, isWake: Bool) {
        guard attention != window.attention || isWake else { return }
        window.attention = attention
        if isWake { window.wakes += 1 }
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

/// Stays whole for as long as the page over it fades, or the ground of the window would shine through both.
private struct Beneath: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.opacity(phase.isIdentity ? 1 : 0.999)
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

/// In a window of an iPad the system lays its three buttons over the upper corner, and does not count them among what
/// it keeps for itself. Here they are, for every page alike: all of it begins under them.
private struct ClearOfWindowButtons: ViewModifier {
    @State private var more: CGFloat = 0

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26, *) {
            content
                .safeAreaPadding(.top, more)
                .onGeometryChange(for: CGFloat.self) { space in
                    max(0, space.containerCornerInsets.topLeading.height - space.safeAreaInsets.top)
                } action: { more = $0 }
        } else {
            content
        }
        #else
        content
        #endif
    }
}
