import SwiftUI
import WeatherFrogKit

/// One window: the places beside the weather of the chosen one.
struct RootView: View {
    /// Below this the list and the weather do not both fit.
    nonisolated private static let narrowWidth: CGFloat = 620

    let services: AppServices

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var widthClass
    #endif
    @State private var weather: WeatherModel
    @State private var window = WindowState()
    @SceneStorage("place") private var placeID: String?
    /// The row the list highlights. Not the same as `placeID`: going back on a narrow screen clears it.
    @State private var selection: Place.ID?
    @State private var column = NavigationSplitViewColumn.sidebar
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic
    @State private var id = UUID()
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
            .sheet(isPresented: $window.isFinding) {
                FindTownView(
                    places: services.places, towns: services.towns, start: weather.place?.coordinate
                ) { choose($0) }
            }
            #if os(iOS)
            .sheet(isPresented: $window.isShowingSettings) {
                SettingsSheet(credit: services.credit)
            }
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
                    placeID = selection
                    column = .detail
                    if selection == Place.hereID, selection != highlighted,
                       services.places.book.isHereOld(at: .now) {
                        services.location.ask()
                    }
                }
                highlighted = nil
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
            .onDisappear { services.listWeather.watch(id, false) }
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
        #if DEBUG
        // `-showMap YES` for pictures, where a sheet cannot be seen.
        if UserDefaults.standard.bool(forKey: "showMap") {
            NavigationStack {
                MapPinView(places: services.places, towns: services.towns, start: weather.place?.coordinate) { _ in }
            }
        } else if let page = UserDefaults.standard.string(forKey: "showPage") {
            PictureOfPage(name: page, credit: services.credit)
        } else {
            main
        }
        #else
        main
        #endif
    }

    @ViewBuilder private var main: some View {
        if !services.places.isLoaded {
            Color(.page)
        } else if services.places.all.isEmpty {
            WelcomeView(window: window, location: services.location)
        } else {
            NavigationSplitView(columnVisibility: $columnVisibility, preferredCompactColumn: $column) {
                PlacesSidebar(
                    places: services.places, listWeather: services.listWeather, credit: services.credit,
                    window: window, windowID: id, columnVisibility: columnVisibility, selection: $selection)
                    .navigationSplitViewColumnWidth(min: 180, ideal: 260)
                    #if os(iOS)
                    .environment(\.isPlaceListAlone, widthClass == .compact)
                    #endif
            } detail: {
                if wantsHere, services.places.book.here == nil {
                    MyLocationDetail(location: services.location, window: window)
                } else {
                    WeatherDetail(weather: weather, credit: services.credit)
                }
            }
            #if os(macOS)
            // The Mac keeps the list beside the weather however narrow the window gets, so it is put away
            // here. Only on crossing the width, so that a person can still bring it back.
            .onGeometryChange(for: Bool.self) { $0.size.width < Self.narrowWidth } action: { isNarrow in
                columnVisibility = isNarrow ? .detailOnly : .all
            }
            #endif
        }
    }

    private func show(_ place: Place?, was old: Place?) {
        guard services.places.isLoaded else { return }
        weather.show(place)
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
        if isFirst { column = .detail }
    }

    /// A town picked in the search.
    private func choose(_ place: Place) {
        services.launchPlaceID = nil
        services.places.use(place)
        placeID = place.id
        selection = place.id
        column = .detail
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

#if DEBUG
/// `-showPage settings`, `about`, `licence` or `credits`, for pictures of what has a window or a sheet
/// of its own.
private struct PictureOfPage: View {
    let name: String
    let credit: CreditModel

    var body: some View {
        switch name {
        case "about": NavigationStack { AboutView(credit: credit) }
        case "licence": NavigationStack { LicenceView() }
        case "credits": NavigationStack { CreditsView(credit: credit) }
        default:
            #if os(macOS)
            SettingsView()
            #else
            SettingsSheet(credit: credit)
            #endif
        }
    }
}
#endif
