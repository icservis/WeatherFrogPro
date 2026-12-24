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
                RowWeather(weather: weather)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The row of the current location, which is there also before anything has been found.
struct MyLocationRow: View {
    let place: Place?
    let weather: PlaceListWeather.Row?

    var body: some View {
        HStack {
            Image(systemName: "location.fill")
                .accessibilityHidden(true)
            VStack(alignment: .leading) {
                Text("My location")
                if case .here(let near?) = place?.kind {
                    Text(verbatim: near.name(in: Locale.current.language))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let weather {
                RowWeather(weather: weather)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

private struct RowWeather: View {
    let weather: PlaceListWeather.Row

    @Environment(\.weatherFormat) private var format

    var body: some View {
        WeatherSymbol(name: weather.symbolName)
            .accessibilityLabel(Text(weather.condition.name))
        Text(format.temperature(weather.temperature))
            .font(.system(.body, design: .rounded, weight: .semibold))
            .monospacedDigit()
            .accessibilityLabel(format.spokenTemperature(weather.temperature))
    }
}
