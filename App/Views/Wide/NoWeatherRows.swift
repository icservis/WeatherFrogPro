import SwiftUI
import WeatherFrogKit

/// What can be done while there is no weather, with the buttons of the phone. Under the words on the sky.
struct NoWeatherRows: View {
    let scene: PageScene
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    let palette: Palette
    let hasWays: Bool
    /// Not beside the list, whose own field is always there.
    let hasField: Bool
    /// How far they keep from the rim and from the foot of the window.
    let top, foot: CGFloat

    var body: some View {
        // Around what comes and goes, or nothing would be there to fade it.
        VStack(spacing: 0) {
            switch scene.way {
            case .find(let way):
                if let search {
                    WaysToAPlace(
                        way: way, isTight: false, hasField: hasField, location: search, window: window,
                        palette: palette)
                        .opacity(hasWays ? 1 : 0)
                        .transition(.opacity)
                }
            case .retry:
                RetryButton(weather: weather, palette: palette).transition(.opacity)
            case .none:
                EmptyView()
            }
        }
        .foregroundStyle(Color(palette.ink))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, top)
        .padding(.bottom, foot)
    }
}
