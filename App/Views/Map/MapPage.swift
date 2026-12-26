import SwiftUI
import WeatherFrogKit

/// A place marked by hand, on a sheet over a phone's page.
struct MapPage: View {
    let services: AppServices
    /// Where the map starts.
    let start: Coordinate?
    let palette: Palette
    let choose: (Place) -> Void
    let close: () -> Void

    var body: some View {
        RaisedPage(title: Text("Choose on a map"), palette: palette, scrolls: false, close: close) {
            MapPinView(places: services.places, towns: services.towns, start: start, choose: choose)
        }
    }
}
