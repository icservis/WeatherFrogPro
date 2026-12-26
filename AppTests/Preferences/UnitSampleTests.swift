import Foundation
import Testing
import WeatherFrogKit

struct UnitSampleTests {
    private static let prague = Coordinate(latitude: 50.09, longitude: 14.42)!
    private static let now = Date(timeIntervalSince1970: 1_781_101_800)

    private var sample: UnitSample {
        var sample = UnitSample(headline: nil, days: [])
        (sample.temperature, sample.wind, sample.rain, sample.pressure) = (-13.6, 3, 7.5, 1019)
        return sample
    }

    private func numbers<Choice: UnitChoice>(_: Choice.Type, _ region: String) -> [String] {
        UnitTile<Choice>.all(sample, locale: Locale(identifier: region)).map {
            [$0.words?.number, $0.words?.sign, $0.unit].compactMap(\.self).joined(separator: " ")
        }
    }

    @Test func eachTileShowsTheWeatherInItsUnit() {
        #expect(numbers(TemperatureChoice.self, "cs_CZ") == ["−14 °C °C", "−14 °C °C", "8 °F °F"])
        #expect(numbers(WindChoice.self, "en_CZ") == [
            "3 m/s m/s", "3 m/s m/s", "11 km/h km/h", "7 mph mph", "6 knots knots",
        ])
        #expect(numbers(RainChoice.self, "cs_CZ") == ["7,5 mm mm", "7,5 mm mm", "0,30 in inches"])
        #expect(numbers(PressureChoice.self, "en_GB") == [
            "1019 mbar mbar", "1019 hPa hPa", "1019 mbar mbar", "30.09 inHg inHg", "764 mmHg mmHg",
        ])
    }

    @Test func automaticMeansWhatTheRegionUses() {
        #expect(numbers(TemperatureChoice.self, "en_US").first == "8 °F °F")
        #expect(numbers(WindChoice.self, "en_US").first == "7 mph mph")
        #expect(numbers(RainChoice.self, "en_US").first == "0.30 in inches")
        #expect(numbers(PressureChoice.self, "en_US").first == "30.09 inHg inHg")
    }

    /// The system writes "mi/h" and "mb" in Czech, beside tiles that say "mph" and "mbar".
    @Test(arguments: ["cs_GB", "cs_US", "cs_DE", "en_GB"])
    func theAutomaticTileSaysTheUnitAsTheTileOfThatUnitDoes(region: String) throws {
        let locale = Locale(identifier: region)
        let wind = try #require(UnitTile<WindChoice>.all(sample, locale: locale).first)
        #expect(wind.words?.sign == wind.unit)
        let pressure = try #require(UnitTile<PressureChoice>.all(sample, locale: locale).first)
        #expect(pressure.words?.sign == pressure.unit)
    }

    @Test func withoutWeatherOnlyTheNamesAreLeft() {
        let tiles = UnitTile<WindChoice>.all(nil, locale: Locale(identifier: "cs_CZ"))
        #expect(tiles.map(\.choice) == WindChoice.allCases)
        #expect(tiles.first?.unit == "m/s")
        #expect(tiles.allSatisfy { $0.words == nil })
    }

    @Test func aValueIsReadWithItsUnit() throws {
        let tiles = UnitTile<TemperatureChoice>.all(sample, locale: Locale(identifier: "en_GB"))
        #expect(try #require(tiles.last?.words).spoken == "8 degrees Fahrenheit")
    }

    @Test func theValuesAreThoseOfNowAndTheRainOfTheWettestDay() throws {
        let forecast = Forecast.sample(at: Self.prague, date: Self.now)
        let headline = try #require(forecast.headline(at: Self.now))
        let days = try #require(forecast.days?.value)
        let sample = UnitSample(headline: headline, days: days)
        #expect(sample.temperature == headline.temperature)
        #expect(sample.wind == headline.wind.speed)
        #expect(sample.pressure == headline.pressure)
        #expect(sample.rain == days.map(\.precipitationAmount).max())
        #expect(!sample.isEmpty)
    }

    /// Each part of the weather expires by itself.
    @Test func whatIsNotKnownIsLeftOut() {
        let days = Forecast.sample(at: Self.prague, date: Self.now).days?.value ?? []
        let rainOnly = UnitSample(headline: nil, days: days)
        #expect(rainOnly.temperature == nil && rainOnly.rain != nil && !rainOnly.isEmpty)
        #expect(UnitSample(headline: nil, days: []).isEmpty)
    }
}
