import SwiftUI
import WeatherFrogKit

/// The smaller numbers of the present weather. One that is missing leaves its place to the next.
struct ValuesSection: View {
    let forecast: Forecast
    let now: Date
    let palette: Palette
    let format: WeatherFormat

    /// Text size over the usual one, in hundredths, because a scaled 1 would be rounded.
    @ScaledMetric(relativeTo: .title2) private var hundredth = 100
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if let headline = forecast.headline(at: now) {
            let columns = typeSize.isAccessibilitySize ? 1 : hundredth > 120 ? 2 : 3
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .topLeading), count: columns),
                alignment: .leading, spacing: columns == 1 ? 22 : 19
            ) {
                ForEach(WeatherValue.all(headline, format: format)) { value in
                    ValueCell(value: value, palette: palette)
                }
            }
            .padding(.horizontal, 20)
        }
    }
}

struct WeatherValue: Identifiable {
    enum Kind { case feelsLike, pressure, humidity, uvIndex, visibility, dewPoint }

    let kind: Kind
    let text: String
    var unit: String?
    var spoken: String?

    var id: Kind { kind }

    var name: LocalizedStringResource {
        switch kind {
        case .feelsLike: LocalizedStringResource("Feels like", comment: "Name over a temperature.")
        case .pressure: "Pressure"
        case .humidity: "Humidity"
        case .uvIndex: "UV index"
        case .visibility: LocalizedStringResource("Visibility", comment: "How far one can see.")
        case .dewPoint: "Dew point"
        }
    }

    /// The six of a moment, without those that are not a number.
    static func all(_ headline: Headline, format: WeatherFormat) -> [WeatherValue] {
        func temperature(_ kind: Kind, _ celsius: Double) -> WeatherValue {
            WeatherValue(kind: kind, text: format.temperature(celsius), spoken: format.spokenTemperature(celsius))
        }
        let pressure = format.pressureParts(headline.pressure)
        let visibility = format.visibilityParts(headline.visibility)
        let uvIndex = Double(headline.uvIndex)
        let all: [(Double, WeatherValue)] = [
            (headline.feelsLike, temperature(.feelsLike, headline.feelsLike)),
            (headline.pressure, WeatherValue(kind: .pressure, text: pressure.value, unit: pressure.unit)),
            (headline.humidity, WeatherValue(kind: .humidity, text: format.percent(headline.humidity))),
            (uvIndex, WeatherValue(kind: .uvIndex, text: format.scaleNumber(uvIndex))),
            (headline.visibility, WeatherValue(kind: .visibility, text: visibility.value, unit: visibility.unit)),
            (headline.dewPoint, temperature(.dewPoint, headline.dewPoint)),
        ]
        return all.filter { $0.0.isFinite }.map(\.1)
    }
}

struct ValueCell: View {
    let value: WeatherValue
    let palette: Palette
    var name = Font.subheadline
    var number = Font.title2.weight(.medium)
    var unit = Font.subheadline.weight(.medium)

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value.name)
                .modifier(SmallLabel(palette: palette, font: name))
            Group {
                if let sign = value.unit {
                    UnitText(value: value.text, unit: sign, unitFont: unit)
                } else {
                    Text(value.text)
                }
            }
            .font(number)
            .tracking(-0.44)
            .foregroundStyle(Color(palette.ink))
            .accessibilityLabel(value.spoken ?? [value.text, value.unit].compactMap(\.self).joined(separator: " "))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }
}
