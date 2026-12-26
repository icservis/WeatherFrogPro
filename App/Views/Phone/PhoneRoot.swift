import SwiftUI
import WeatherFrogKit

/// Decides what a phone-sized window shows.
struct PhoneRoot: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    /// "My location" is chosen and there is no position yet.
    let isSearchingHere: Bool
    @Binding var selection: Place.ID?

    var body: some View {
        switch window.page {
        case .today, .chart:
            // The present chart comes over Today, until it gets a page of its own.
            TodayPage(
                weather: weather, credit: services.credit.credit, window: window,
                search: isSearchingHere ? services.location : nil, sounds: services.sounds)
                #if os(macOS)
                // The sky goes on up to the edge of the window, and the page names its place.
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
                .toolbar(removing: .title)
                #endif
        case .places:
            PhonePlaces(services: services, window: window, selection: $selection)
        }
    }
}

/// The list as it is beside the weather, until it gets a page of its own.
private struct PhonePlaces: View {
    let services: AppServices
    let window: WindowState
    @Binding var selection: Place.ID?

    /// Not the window's: when that gets wider, the list beside the weather comes before this one goes, which
    /// would stop the weather of both.
    @State private var id = UUID()

    var body: some View {
        NavigationStack {
            PlacesSidebar(
                places: services.places, listWeather: services.listWeather, credit: services.credit,
                window: window, windowID: id, columnVisibility: .all, selection: $selection)
                .environment(\.isPlaceListAlone, true)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { window.page = .today }
                    }
                }
        }
        // A row that is still highlighted could not be chosen.
        .onAppear { selection = nil }
    }
}
