import SwiftUI
import WeatherFrogKit

/// The places of a phone-sized window, with the search among them while `window.isFinding`.
/// For now the list as it is beside the weather, and the search on its old sheet.
struct PlacesPage: View {
    let services: AppServices
    let window: WindowState
    /// Where the map starts.
    let start: Coordinate?
    let look: PhoneLook
    @Binding var selection: Place.ID?
    let choose: (Place) -> Void

    /// Not the window's: when that gets wider, the list beside the weather comes before this one goes, which
    /// would stop the weather of both.
    @State private var id = UUID()

    var body: some View {
        @Bindable var window = window
        NavigationStack {
            PlacesSidebar(
                places: services.places, listWeather: services.listWeather, credit: services.credit,
                window: window, windowID: id,
                // A search from another page does not ask for the weather of the places behind it.
                columnVisibility: window.page == .places ? .all : .detailOnly, selection: $selection)
                .environment(\.isPlaceListAlone, true)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { window.page = .today }
                    }
                }
        }
        .sheet(isPresented: $window.isFinding) {
            FindTownView(places: services.places, towns: services.towns, start: start, choose: choose)
                .modifier(OwnAppearance(isPresented: true))
        }
        // A row that is still highlighted could not be chosen.
        .onAppear { selection = nil }
    }
}
