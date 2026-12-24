import SwiftUI

/// A condition's SF Symbol. Not multicolor: its white clouds vanish on a light background.
struct WeatherSymbol: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .symbolVariant(.fill)
            .symbolRenderingMode(.hierarchical)
    }
}
