import Foundation

/// Puts weather numbers into words. They come in metric units; the choices and the locale say how they
/// are shown.
public struct WeatherFormat: Sendable, Hashable {
    public let choices: UnitChoices
    public let locale: Locale
    /// The choices with every `automatic` replaced by what it means in this region. Found once, for the system takes
    /// its time to answer and a page asks with each of its numbers.
    public let units: UnitChoices

    public init(choices: UnitChoices = UnitChoices(), locale: Locale = .current) {
        self.choices = choices
        self.locale = locale
        units = Self.units(choices, in: locale)
    }

    private static func units(_ choices: UnitChoices, in locale: Locale) -> UnitChoices {
        var units = choices
        let system = locale.measurementSystem
        if units.temperature == .automatic {
            // Also follows the temperature unit set in the system's settings.
            units.temperature = UnitTemperature(forLocale: locale, usage: .weather) == .fahrenheit
                ? .fahrenheit : .celsius
        }
        if units.wind == .automatic {
            units.wind = locale.region?.identifier == "CZ" ? .metersPerSecond
                : system == .metric ? .kilometersPerHour : .milesPerHour
        }
        if units.rain == .automatic {
            units.rain = system == .us ? .inches : .millimeters
        }
        if units.pressure == .automatic {
            units.pressure = system == .us ? .inchesOfMercury : system == .uk ? .millibars : .hectopascals
        }
        return units
    }

    public var temperatureUnit: TemperatureUnit { units.temperature == .fahrenheit ? .fahrenheit : .celsius }

    var rainUnit: RainUnit { units.rain == .inches ? .inches : .millimeters }

    // MARK: Temperature

    /// Without the letter of the unit, as in "8°".
    public func temperature(_ celsius: Double) -> String {
        "\(number(degrees(celsius), decimals: 0))°"
    }

    /// With the unit spelled out, for VoiceOver.
    public func spokenTemperature(_ celsius: Double) -> String {
        let unit: UnitTemperature = temperatureUnit == .fahrenheit ? .fahrenheit : .celsius
        return measurement(degrees(celsius), unit, decimals: 0, width: .wide)
    }

    private func degrees(_ celsius: Double) -> Double {
        rounded(temperatureUnit.value(celsius: celsius), decimals: 0)
    }

    // MARK: Wind

    public func windSpeed(_ metersPerSecond: Double) -> String {
        wind(metersPerSecond, width: .abbreviated)
    }

    public func spokenWindSpeed(_ metersPerSecond: Double) -> String {
        wind(metersPerSecond, width: .wide)
    }

    /// The number and the unit of `windSpeed` apart, for a row that names the unit once.
    public func windParts(_ metersPerSecond: Double) -> (value: String, unit: String) {
        let (value, unit) = windValue(metersPerSecond)
        return parts(value, unit, decimals: 0)
    }

    private func wind(_ metersPerSecond: Double, width: Width<UnitSpeed>) -> String {
        let (value, unit) = windValue(metersPerSecond)
        return measurement(value, unit, decimals: 0, width: width)
    }

    private func windValue(_ metersPerSecond: Double) -> (Double, UnitSpeed) {
        let unit: UnitSpeed = switch units.wind {
        case .automatic, .metersPerSecond: .metersPerSecond
        case .kilometersPerHour: .kilometersPerHour
        case .milesPerHour: .milesPerHour
        case .knots: .knots
        }
        let value = Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).converted(to: unit).value
        return (rounded(value, decimals: 0), unit)
    }

    // MARK: Rain

    public func rainAmount(_ millimeters: Double) -> String {
        rain(millimeters, width: .abbreviated)
    }

    public func spokenRainAmount(_ millimeters: Double) -> String {
        rain(millimeters, width: .wide)
    }

    /// The number and the unit of `rainAmount` apart.
    public func rainParts(_ millimeters: Double) -> (value: String, unit: String) {
        let (value, unit, decimals) = rainValue(millimeters)
        return parts(value, unit, decimals: decimals)
    }

    /// Whether `rainAmount` would say more than zero.
    public func showsRain(_ millimeters: Double) -> Bool {
        rainValue(millimeters).value > 0
    }

    private func rain(_ millimeters: Double, width: Width<UnitLength>) -> String {
        let (value, unit, decimals) = rainValue(millimeters)
        return measurement(value, unit, decimals: decimals, width: width)
    }

    /// Inches with two decimals. Millimetres with one below 10, none from there on.
    private func rainValue(_ millimeters: Double) -> (value: Double, unit: UnitLength, decimals: Int) {
        if rainUnit == .inches {
            return (rounded(millimeters / rainUnit.millimetersPerUnit, decimals: 2), .inches, 2)
        }
        let tenths = rounded(millimeters, decimals: 1)
        return tenths < 10 ? (tenths, .millimeters, 1) : (rounded(millimeters, decimals: 0), .millimeters, 0)
    }

    // MARK: Others

    public func pressure(_ hectopascals: Double) -> String {
        let (value, unit, decimals) = pressureValue(hectopascals)
        return measurement(value, unit, decimals: decimals, width: .abbreviated)
    }

    /// The number and the unit of `pressure` apart.
    public func pressureParts(_ hectopascals: Double) -> (value: String, unit: String) {
        let (value, unit, decimals) = pressureValue(hectopascals)
        return parts(value, unit, decimals: decimals)
    }

    private func pressureValue(_ hectopascals: Double) -> (value: Double, unit: UnitPressure, decimals: Int) {
        let unit: UnitPressure = switch units.pressure {
        case .automatic, .hectopascals: .hectopascals
        case .millibars: .millibars
        case .inchesOfMercury: .inchesOfMercury
        case .millimetersOfMercury: .millimetersOfMercury
        }
        let decimals = unit == .inchesOfMercury ? 2 : 0
        let value = Measurement(value: hectopascals, unit: UnitPressure.hectopascals).converted(to: unit).value
        return (rounded(value, decimals: decimals), unit, decimals)
    }

    /// How far one can see, number and unit apart: kilometres, or miles where roads are measured in them.
    /// One decimal below 10, unless it is a zero.
    public func visibilityParts(_ meters: Double) -> (value: String, unit: String) {
        let unit: UnitLength = locale.measurementSystem == .metric ? .kilometers : .miles
        let value = Measurement(value: meters, unit: UnitLength.meters).converted(to: unit).value
        let tenths = rounded(value, decimals: 1)
        let decimals = tenths < 10 && tenths != tenths.rounded() ? 1 : 0
        return parts(rounded(value, decimals: decimals), unit, decimals: decimals)
    }

    /// A share from 0 to 1.
    public func percent(_ share: Double) -> String {
        (share + 0).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    /// A compass direction, in words.
    public func direction(_ degrees: Double) -> String {
        measurement(rounded(degrees, decimals: 0), UnitAngle.degrees, decimals: 0, width: .wide)
    }

    /// A bare number, for the labels of a scale whose values are already in the chosen unit.
    public func scaleNumber(_ value: Double) -> String {
        withMinus((value + 0).formatted(.number.locale(locale)))
    }

    // MARK: Helpers

    private typealias Width<U: Dimension> = Measurement<U>.FormatStyle.UnitWidth

    private func rounded(_ value: Double, decimals: Int) -> Double {
        let factor = pow(10, Double(decimals))
        // Adding zero turns "-0" into "0".
        return (value * factor).rounded() / factor + 0
    }

    private func style(decimals: Int) -> FloatingPointFormatStyle<Double> {
        // Only a pressure gets past a thousand, and weather reports write "1015 hPa".
        .number.precision(.fractionLength(decimals)).grouping(.never)
    }

    private func number(_ value: Double, decimals: Int) -> String {
        withMinus(value.formatted(style(decimals: decimals).locale(locale)))
    }

    /// Most locales write a hyphen, which is lost beside figures. The minus is as wide as the plus.
    private func withMinus(_ number: String) -> String {
        number.replacing("-", with: "\u{2212}")
    }

    /// Number and unit apart, as the locale writes them.
    private func parts<U: Dimension>(_ value: Double, _ unit: U, decimals: Int) -> (value: String, unit: String) {
        let text = Measurement(value: value, unit: unit).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: style(decimals: decimals))
                .locale(locale).attributed)
        var parts = (value: "", unit: "")
        for run in text.runs {
            switch run.measurement {
            case .value: parts.value += String(text[run.range].characters)
            case .unit: parts.unit += String(text[run.range].characters)
            default: break
            }
        }
        parts.unit = Self.sign(unit) ?? parts.unit
        return parts
    }

    /// Where the system writes a unit otherwise than the settings name it: "mi/h", "mb" and "mm Hg" in Czech.
    private static func sign(_ unit: Dimension) -> String? {
        switch unit {
        case UnitSpeed.milesPerHour: "mph"
        case UnitPressure.millibars: "mbar"
        case UnitPressure.millimetersOfMercury: "mmHg"
        default: nil
        }
    }

    private func measurement<U: Dimension>(_ value: Double, _ unit: U, decimals: Int, width: Width<U>) -> String {
        let style = Measurement<U>.FormatStyle.measurement(
            width: width, usage: .asProvided, numberFormatStyle: style(decimals: decimals)).locale(locale)
        var text = Measurement(value: value, unit: unit).formatted(style.attributed)
        if width == .abbreviated, let sign = Self.sign(unit),
           let run = text.runs.first(where: { $0.measurement == .unit }) {
            text.replaceSubrange(run.range, with: AttributedString(sign))
        }
        return String(text.characters)
    }
}
