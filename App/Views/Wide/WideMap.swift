import SwiftUI
import WeatherFrogKit

/// A place marked by hand, in the place of the page.
struct WideMap: View {
    let services: AppServices
    /// The middle of the map at first.
    let start: Coordinate?
    /// The page's, with the window's size.
    let stage: WideStage
    let palette: Palette
    let mood: FrogMood
    let choose: (Place) -> Void

    var body: some View {
        MapPinView(places: services.places, towns: services.towns, start: start, choose: choose)
            .padding(.top, stage.wordsTop + 60)
            .frame(width: stage.sheetWidth, height: stage.height)
    }
}
