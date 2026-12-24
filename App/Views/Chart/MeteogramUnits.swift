import Foundation
import WeatherFrogKit

/// The one place where the chart picks its units, until there are settings.
/// It follows the locale, as `WeatherText` does.
struct MeteogramUnits: Hashable {
    var temperature: TemperatureUnit
    var rain: RainUnit

    static var current: MeteogramUnits {
        let locale = Locale.current
        return MeteogramUnits(
            temperature: UnitTemperature(forLocale: locale, usage: .weather) == .fahrenheit ? .fahrenheit : .celsius,
            rain: locale.measurementSystem == .us ? .inches : .millimeters)
    }

    var rainSymbol: String {
        // "in" for inches would read as the word.
        rain == .inches ? String(localized: "inches", comment: "Unit of rain, as in Rain in inches.") : UnitLength.millimeters.symbol
    }

    /// The number and the unit of `WeatherText.windSpeed` apart, for a row that names the unit once.
    static func wind(_ metersPerSecond: Double) -> (value: String, unit: String) {
        let text = Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).formatted(
            .measurement(width: .abbreviated, usage: .general, numberFormatStyle: .number.precision(.fractionLength(0)))
                .attributed)
        var value = ""
        var unit = ""
        for run in text.runs {
            switch run.measurement {
            case .value: value += String(text[run.range].characters)
            case .unit: unit += String(text[run.range].characters)
            default: break
            }
        }
        return (value, unit)
    }
}
