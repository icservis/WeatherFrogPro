import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct WeatherFormatTests {
    private static let us = Locale(identifier: "en_US")
    private static let gb = Locale(identifier: "en_GB")
    private static let cz = Locale(identifier: "cs_CZ")

    private func format(_ locale: Locale, _ choices: UnitChoices = UnitChoices()) -> WeatherFormat {
        WeatherFormat(choices: choices, locale: locale)
    }

    @Test(arguments: [
        (us, UnitChoices(temperature: .fahrenheit, wind: .milesPerHour, rain: .inches, pressure: .inchesOfMercury)),
        (gb, UnitChoices(temperature: .celsius, wind: .milesPerHour, rain: .millimeters, pressure: .millibars)),
        (cz, UnitChoices(temperature: .celsius, wind: .metersPerSecond, rain: .millimeters, pressure: .hectopascals)),
    ])
    func whatAutomaticMeans(locale: Locale, units: UnitChoices) {
        #expect(format(locale).units == units)
    }

    @Test func automaticInTheUnitedStates() {
        let format = format(Self.us)
        #expect(format.temperature(8) == "46°")
        #expect(format.spokenTemperature(8) == "46 degrees Fahrenheit")
        #expect(format.windSpeed(3) == "7 mph")
        #expect(format.spokenWindSpeed(3) == "7 miles per hour")
        #expect(format.rainAmount(2.4) == "0.09 in")
        #expect(format.spokenRainAmount(25.4) == "1.00 inches")
        #expect(format.pressure(1013.25) == "29.92 inHg")
        #expect(format.percent(0.7) == "70%")
    }

    @Test func automaticInBritain() {
        let format = format(Self.gb)
        #expect(format.temperature(8) == "8°")
        #expect(format.spokenTemperature(8) == "8 degrees Celsius")
        #expect(format.windSpeed(3) == "7 mph")
        #expect(format.rainAmount(2.4) == "2.4 mm")
        #expect(format.pressure(1013.25) == "1013 mbar")
        #expect(format.percent(0.7) == "70%")
    }

    @Test func automaticInCzechia() {
        let format = format(Self.cz)
        #expect(format.temperature(8) == "8°")
        #expect(format.spokenTemperature(8) == "8 stupňů Celsia")
        #expect(format.windSpeed(3) == "3 m/s")
        #expect(format.rainAmount(2.4) == "2,4 mm")
        #expect(format.pressure(1013.25) == "1013 hPa")
        #expect(format.percent(0.7) == "70\u{a0}%")
    }

    @Test(arguments: [
        (us, TemperatureChoice.celsius, "−5°"), (us, .fahrenheit, "23°"),
        (gb, .celsius, "−5°"), (gb, .fahrenheit, "23°"),
        (cz, .celsius, "−5°"), (cz, .fahrenheit, "23°"),
    ])
    func temperatureChoices(locale: Locale, choice: TemperatureChoice, text: String) {
        let format = format(locale, UnitChoices(temperature: choice))
        #expect(format.temperature(-5) == text)
        #expect(format.temperatureUnit == (choice == .fahrenheit ? .fahrenheit : .celsius))
    }

    @Test(arguments: [
        (us, WindChoice.metersPerSecond, "10 m/s"), (us, .kilometersPerHour, "36 km/h"),
        (us, .milesPerHour, "22 mph"), (us, .knots, "19 kn"),
        (gb, .metersPerSecond, "10 m/s"), (gb, .kilometersPerHour, "36 km/h"),
        (gb, .milesPerHour, "22 mph"), (gb, .knots, "19 kn"),
        (cz, .metersPerSecond, "10 m/s"), (cz, .kilometersPerHour, "36 km/h"),
        (cz, .milesPerHour, "22 mi/h"), (cz, .knots, "19 kn"),
    ])
    func windChoices(locale: Locale, choice: WindChoice, text: String) {
        let format = format(locale, UnitChoices(wind: choice))
        #expect(format.windSpeed(10) == text)
        let parts = format.windParts(10)
        #expect("\(parts.value) \(parts.unit)" == text)
    }

    @Test(arguments: [
        (us, RainChoice.millimeters, "3.0 mm"), (us, .inches, "0.12 in"),
        (gb, .millimeters, "3.0 mm"), (gb, .inches, "0.12 in"),
        (cz, .millimeters, "3,0 mm"), (cz, .inches, "0,12 in"),
    ])
    func rainChoices(locale: Locale, choice: RainChoice, text: String) {
        let format = format(locale, UnitChoices(rain: choice))
        #expect(format.rainAmount(3) == text)
        let parts = format.rainParts(3)
        #expect("\(parts.value) \(parts.unit)" == text)
        #expect(format.rainUnit == (choice == .inches ? .inches : .millimeters))
    }

    @Test(arguments: [
        (us, PressureChoice.hectopascals, "1000 hPa"), (us, .millibars, "1000 mbar"),
        (us, .inchesOfMercury, "29.53 inHg"), (us, .millimetersOfMercury, "750 mmHg"),
        (gb, .hectopascals, "1000 hPa"), (gb, .millibars, "1000 mbar"),
        (gb, .inchesOfMercury, "29.53 inHg"), (gb, .millimetersOfMercury, "750 mm Hg"),
        (cz, .hectopascals, "1000 hPa"), (cz, .millibars, "1000 mb"),
        (cz, .inchesOfMercury, "29,53 inHg"), (cz, .millimetersOfMercury, "750 mm Hg"),
    ])
    func pressureChoices(locale: Locale, choice: PressureChoice, text: String) {
        #expect(format(locale, UnitChoices(pressure: choice)).pressure(1000) == text)
    }

    @Test(arguments: [us, gb, cz])
    func millimetresLoseTheirDecimalFromTen(locale: Locale) {
        let format = format(locale, UnitChoices(rain: .millimeters))
        #expect(format.rainAmount(9.94).hasPrefix(locale == Self.cz ? "9,9" : "9.9"))
        #expect(format.rainAmount(9.96) == "10 mm")
        #expect(format.rainAmount(28.4) == "28 mm")
    }

    @Test(arguments: [us, gb, cz])
    func noNegativeZero(locale: Locale) {
        for choice in TemperatureChoice.allCases {
            let format = format(locale, UnitChoices(temperature: choice))
            // Just under zero in the unit that is shown.
            let celsius = format.temperatureUnit == .fahrenheit ? -17.9 : -0.4
            #expect(format.temperature(celsius) == "0°")
            #expect(format.spokenTemperature(celsius).hasPrefix("0 "))
        }
        for choice in WindChoice.allCases {
            #expect(format(locale, UnitChoices(wind: choice)).windSpeed(-0.0).hasPrefix("0 "))
        }
        for choice in RainChoice.allCases {
            let format = format(locale, UnitChoices(rain: choice))
            #expect(format.rainAmount(-0.0).hasPrefix("0"))
            #expect(!format.showsRain(-0.0))
        }
        #expect(format(locale).percent(-0.0).hasPrefix("0"))
        #expect(format(locale).scaleNumber(-0.0) == "0")
    }

    @Test func pressureComesApart() {
        #expect(format(Self.cz).pressureParts(1019) == ("1019", "hPa"))
        #expect(format(Self.us).pressureParts(1019).value == "30.09")
    }

    @Test(arguments: [
        (400.0, "0,4"), (2_000, "2"), (7_250, "7,3"), (9_960, "10"), (24_000, "24"), (0, "0"),
    ])
    func visibilityInKilometres(meters: Double, text: String) {
        #expect(format(Self.cz).visibilityParts(meters) == (text, "km"))
    }

    @Test(arguments: [us, gb])
    func visibilityInMiles(locale: Locale) {
        #expect(format(locale).visibilityParts(16_093.44) == ("10", "mi"))
    }

    @Test func rainTooSmallToShow() {
        #expect(!format(Self.cz).showsRain(0.04))
        #expect(format(Self.cz).showsRain(0.05))
        #expect(!format(Self.us).showsRain(0.12))
        #expect(format(Self.us).showsRain(0.13))
    }
}
