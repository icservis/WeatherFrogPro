import SwiftUI
import WeatherFrogKit

/// One window: the places beside the weather of the chosen one.
struct RootView: View {
    /// Below this the list and the weather do not both fit.
    nonisolated private static let narrowWidth: CGFloat = 620

    let services: AppServices

    @State private var weather: WeatherModel
    @State private var window = WindowState()
    @SceneStorage("place") private var placeID: String?
    /// The row the list highlights. Not the same as `placeID`: going back on a narrow screen clears it.
    @State private var selection: Place.ID?
    @State private var column = NavigationSplitViewColumn.sidebar
    @State private var columnVisibility = NavigationSplitViewVisibility.automatic
    @State private var id = UUID()

    init(services: AppServices) {
        self.services = services
        _weather = State(initialValue: services.makeWeatherModel())
    }

    var body: some View {
        @Bindable var window = window
        content
            .tint(Color(.leaf))
            .sheet(isPresented: $window.isFinding) {
                FindTownView(places: services.places, towns: services.towns) { choose($0) }
            }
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
                }
            }
            .onChange(of: weather.state) { services.listWeather.refresh() }
            .onDisappear { services.listWeather.watch(id, false) }
    }

    /// The window's own place, or a stand-in when that one is gone. `nil` until the places are read,
    /// so that the stand-in never replaces what the window remembers.
    private var shown: Place? {
        guard services.places.isLoaded else { return nil }
        let wanted = services.launchPlaceID ?? placeID
        return wanted.flatMap(services.places.book.place(withID:)) ?? services.places.fallback
    }

    @ViewBuilder private var content: some View {
        if !services.places.isLoaded {
            Color(.page)
        } else if services.places.all.isEmpty {
            WelcomeView(window: window)
        } else {
            NavigationSplitView(columnVisibility: $columnVisibility, preferredCompactColumn: $column) {
                PlacesSidebar(
                    places: services.places, listWeather: services.listWeather, credit: services.credit,
                    window: window, windowID: id, columnVisibility: columnVisibility, selection: $selection)
                    .navigationSplitViewColumnWidth(min: 180, ideal: 260)
            } detail: {
                WeatherDetail(weather: weather, credit: services.credit)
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
            selection = nil
            return
        }
        placeID = place.id
        services.places.use(place)
        // The first place opens on the weather. Later the highlight follows, but a narrow screen
        // that stands on the list is not pushed away from it.
        let isFirst = old == nil || old == place
        if isFirst || selection != nil { selection = place.id }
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
            // Looking at a recent place counts as using it.
            if let place = weather.place { services.places.use(place) }
        }
        services.listWeather.refresh()
    }
}
