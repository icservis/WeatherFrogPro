import Foundation
import WeatherFrogKit

/// The weather that shows in the settings what each unit looks like. What is not known is `nil`.
struct UnitSample: Sendable, Hashable {
    var temperature, wind, rain, pressure: Double?

    /// - Parameter days: those on the page of the place. The wettest of them, because the "0 mm" of a dry one
    ///   would say nothing about the unit.
    init(headline: Headline?, days: [DayForecast]) {
        temperature = headline?.temperature.known
        wind = headline?.wind.speed.known
        rain = days.compactMap(\.precipitationAmount.known).max()
        pressure = headline?.pressure.known
    }

    /// Without any weather there is nobody to credit either.
    var isEmpty: Bool { [temperature, wind, rain, pressure].allSatisfy { $0 == nil } }
}

extension Double {
    fileprivate var known: Double? { isFinite ? self : nil }
}

/// A value in some unit.
struct UnitWords: Sendable, Hashable {
    var number: String
    /// As it stands behind the number: the unit's name, or for that of rain in inches the shorter "in".
    var sign: String
    var spoken: String
}

/// The units of one quantity, with "automatic" first.
protocol UnitChoice: RawRepresentable<String>, CaseIterable, Hashable, Sendable where AllCases == [Self] {
    static var automatic: Self { get }
    static var place: WritableKeyPath<UnitChoices, Self> & Sendable { get }
    static func value(in sample: UnitSample) -> Double?
    static func words(_ value: Double, _ format: WeatherFormat) -> UnitWords
    /// `nil` for the automatic choice.
    var name: String? { get }
}

/// One choice as the settings show it.
struct UnitTile<Choice: UnitChoice>: Identifiable, Hashable {
    let choice: Choice
    /// Of the unit it means, so for the automatic choice of the one it means here.
    let unit: String
    /// `nil` without weather.
    let words: UnitWords?

    var id: Choice { choice }

    static func all(_ sample: UnitSample?, locale: Locale) -> [UnitTile] {
        Choice.allCases.map { choice in
            var choices = UnitChoices()
            choices[keyPath: Choice.place] = choice
            let format = WeatherFormat(choices: choices, locale: locale)
            return UnitTile(
                choice: choice, unit: format.units[keyPath: Choice.place].name ?? "",
                words: sample.flatMap(Choice.value).map { Choice.words($0, format) })
        }
    }
}

extension TemperatureChoice: UnitChoice {
    static var place: WritableKeyPath<UnitChoices, Self> & Sendable { \.temperature }

    static func value(in sample: UnitSample) -> Double? { sample.temperature }

    static func words(_ value: Double, _ format: WeatherFormat) -> UnitWords {
        UnitWords(
            number: format.temperature(value).replacing("°", with: ""),
            sign: format.units.temperature.name ?? "", spoken: format.spokenTemperature(value))
    }

    var name: String? {
        switch self {
        case .automatic: nil
        case .celsius: "°C"
        case .fahrenheit: "°F"
        }
    }
}

extension WindChoice: UnitChoice {
    static var place: WritableKeyPath<UnitChoices, Self> & Sendable { \.wind }

    static func value(in sample: UnitSample) -> Double? { sample.wind }

    static func words(_ value: Double, _ format: WeatherFormat) -> UnitWords {
        let parts = format.windParts(value)
        return UnitWords(number: parts.value, sign: format.units.wind.name ?? "", spoken: format.spokenWindSpeed(value))
    }

    var name: String? {
        switch self {
        case .automatic: nil
        case .metersPerSecond: "m/s"
        case .kilometersPerHour: "km/h"
        case .milesPerHour: "mph"
        case .knots: String(localized: "knots", comment: "Unit of wind speed.")
        }
    }
}

extension RainChoice: UnitChoice {
    static var place: WritableKeyPath<UnitChoices, Self> & Sendable { \.rain }

    static func value(in sample: UnitSample) -> Double? { sample.rain }

    static func words(_ value: Double, _ format: WeatherFormat) -> UnitWords {
        let parts = format.rainParts(value)
        return UnitWords(number: parts.value, sign: parts.unit, spoken: format.spokenRainAmount(value))
    }

    var name: String? {
        switch self {
        case .automatic: nil
        case .millimeters: "mm"
        case .inches: String(localized: "inches", comment: "Unit of rain, as in Rain in inches.")
        }
    }
}

extension PressureChoice: UnitChoice {
    static var place: WritableKeyPath<UnitChoices, Self> & Sendable { \.pressure }

    static func value(in sample: UnitSample) -> Double? { sample.pressure }

    static func words(_ value: Double, _ format: WeatherFormat) -> UnitWords {
        let parts = format.pressureParts(value)
        return UnitWords(number: parts.value, sign: format.units.pressure.name ?? "", spoken: format.pressure(value))
    }

    var name: String? {
        switch self {
        case .automatic: nil
        case .hectopascals: "hPa"
        case .millibars: "mbar"
        case .inchesOfMercury: "inHg"
        case .millimetersOfMercury: "mmHg"
        }
    }
}
