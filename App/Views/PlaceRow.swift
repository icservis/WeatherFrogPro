import SwiftUI
import WeatherFrogKit

struct PlaceRow: View {
    let place: Place
    let weather: PlaceListWeather.Row?
    /// Another row has the same name, so this one says where it is.
    let needsArea: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(verbatim: PlaceText.name(place))
                if needsArea, let area = PlaceText.area(of: place) {
                    Text(verbatim: area)
                        .font(.caption)
                        // Not the soft ink: this one turns light on a selected row.
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let weather {
                WeatherSymbol(name: weather.symbolName)
                    .accessibilityLabel(Text(weather.condition.name))
                Text(WeatherText.temperature(weather.temperature))
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
