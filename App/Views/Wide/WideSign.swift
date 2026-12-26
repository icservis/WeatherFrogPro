import SwiftUI

/// What stands in the place of the number while there is no weather.
struct WideSign: View {
    let weather: WeatherModel
    let search: LocationModel?
    let stage: WideStage
    /// Where the number would stand, and the frog under it.
    let number: WideNumber
    let palette: Palette
    let isResting: Bool

    var body: some View {
        EmptyView()
    }
}
