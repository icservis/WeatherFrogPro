import Foundation

/// Numbers come in metric units. The user's locale decides how they are shown.
enum WeatherText {
    static func temperature(_ celsius: Double) -> String {
        let unit = UnitTemperature(forLocale: .current, usage: .weather)
        let value = Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit).value
        // Adding zero turns "-0" into "0".
        return Measurement(value: value.rounded() + 0, unit: unit).formatted(
            .measurement(width: .narrow, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    static func windSpeed(_ metersPerSecond: Double) -> String {
        Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).formatted(
            .measurement(width: .abbreviated, usage: .general, numberFormatStyle: .number.precision(.fractionLength(0))))
    }

    static func rainAmount(_ millimeters: Double) -> String {
        Measurement(value: millimeters, unit: UnitLength.millimeters).formatted(
            .measurement(width: .abbreviated, usage: .rainfall, numberFormatStyle: .number.precision(.fractionLength(0...1))))
    }

    static func pressure(_ hectopascals: Double) -> String {
        Measurement(value: hectopascals, unit: UnitPressure.hectopascals).formatted(
            .measurement(width: .abbreviated, usage: .barometric))
    }

    /// A share from 0 to 1.
    static func percent(_ share: Double) -> String {
        share.formatted(.percent.precision(.fractionLength(0)))
    }
}

extension FormatStyle where Self == Date.FormatStyle {
    /// A style that reads the clock and calendar of one place.
    static func inZone(_ timeZone: TimeZone) -> Self {
        Date.FormatStyle(timeZone: timeZone)
    }
}
