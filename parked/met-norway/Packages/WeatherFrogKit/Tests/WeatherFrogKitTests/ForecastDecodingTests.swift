import Foundation
import Testing
@testable import WeatherFrogKit

private func forecast(_ place: String) throws -> Forecast {
    try Forecast(data: Fixtures.data("forecast-\(place).json"))
}

private func date(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
}

@Suite struct ForecastDecodingTests {
    @Test(arguments: [("oslo", 84), ("prague", 92), ("longyearbyen", 89)])
    func decodesEveryStep(place: String, count: Int) throws {
        let forecast = try forecast(place)
        #expect(forecast.steps.count == count)
        #expect(forecast.steps.first?.time == (try date("2026-12-24T14:00:00Z")))
        #expect(zip(forecast.steps, forecast.steps.dropFirst()).allSatisfy { $0.time < $1.time })
        #expect(forecast.steps.allSatisfy { $0.instant.airTemperature != nil })
    }

    /// Re-encodes what was modelled and compares with every number in the file,
    /// so a mistyped key cannot silently become `nil`.
    @Test(arguments: ["oslo", "prague", "longyearbyen"])
    func noNumberIsLost(place: String) throws {
        let json = try #require(
            JSONSerialization.jsonObject(with: Fixtures.data("forecast-\(place).json")) as? [String: Any])
        let properties = try #require(json["properties"] as? [String: Any])
        let series = try #require(properties["timeseries"] as? [[String: Any]])
        let steps = try forecast(place).steps

        for (raw, step) in zip(series, steps) {
            let data = try #require(raw["data"] as? [String: [String: Any]])
            let instant = data["instant"]?["details"] as? [String: Double] ?? [:]
            #expect(Mirror(reflecting: step.instant).numbers.sorted() == instant.values.sorted())

            let periods = [("next_1_hours", step.next1Hours),
                           ("next_6_hours", step.next6Hours),
                           ("next_12_hours", step.next12Hours)]
            for (key, period) in periods {
                #expect((data[key] != nil) == (period != nil))
                let details = data[key]?["details"] as? [String: Double] ?? [:]
                let modelled = period.map { Mirror(reflecting: $0).numbers } ?? []
                #expect(modelled.sorted() == details.values.sorted())
            }
        }
    }

    @Test func readsTheHeaderValues() throws {
        let oslo = try forecast("oslo")
        #expect(oslo.coordinate == Coordinate(latitude: 59.91, longitude: 10.75))
        #expect(oslo.altitude == 3)
        #expect(oslo.updatedAt == (try date("2026-12-24T13:28:17Z")))
        #expect(oslo.units["wind_speed"] == "m/s")
    }

    /// One literal value per model guards against swapped keys.
    @Test func mapsValuesToTheRightNames() throws {
        let first = try #require(try forecast("oslo").steps.first)
        let raw = try #require(try Self.firstData(of: "oslo"))
        let instant = try #require(raw["instant"]?["details"] as? [String: Double])
        let sixHours = try #require(raw["next_6_hours"]?["details"] as? [String: Double])

        #expect(first.instant.windSpeed == instant["wind_speed"])
        #expect(first.instant.airTemperaturePercentile10 == instant["air_temperature_percentile_10"])
        #expect(first.instant.airTemperaturePercentile90 == instant["air_temperature_percentile_90"])
        #expect(first.next6Hours?.airTemperatureMin == sixHours["air_temperature_min"])
        #expect(first.next6Hours?.airTemperatureMax == sixHours["air_temperature_max"])
        #expect(first.next6Hours?.precipitationAmountMin == sixHours["precipitation_amount_min"])
        #expect(first.next6Hours?.precipitationAmountMax == sixHours["precipitation_amount_max"])
        #expect(sixHours["air_temperature_min"] != sixHours["air_temperature_max"])
    }

    private static func firstData(of place: String) throws -> [String: [String: Any]]? {
        let json = try JSONSerialization.jsonObject(with: Fixtures.data("forecast-\(place).json"))
        let properties = (json as? [String: Any])?["properties"] as? [String: Any]
        let series = properties?["timeseries"] as? [[String: Any]]
        return series?.first?["data"] as? [String: [String: Any]]
    }

    @Test func nordicOnlyValuesArePresentForOslo() throws {
        let first = try #require(try forecast("oslo").steps.first)
        #expect(first.instant.windSpeedOfGust != nil)
        #expect(first.instant.airTemperaturePercentile10 != nil)
        #expect(first.instant.airTemperaturePercentile90 != nil)
        #expect(first.instant.windSpeedPercentile10 != nil)
        #expect(first.instant.windSpeedPercentile90 != nil)
        #expect(first.next1Hours?.probabilityOfPrecipitation != nil)
        #expect(first.next1Hours?.probabilityOfThunder != nil)
        #expect(first.next1Hours?.precipitationAmountMin != nil)
        #expect(first.next1Hours?.precipitationAmountMax != nil)
        #expect(first.next12Hours?.symbolConfidence != nil)
    }

    @Test func nordicOnlyValuesAreNilForPrague() throws {
        for step in try forecast("prague").steps {
            #expect(step.instant.windSpeedOfGust == nil)
            #expect(step.instant.airTemperaturePercentile10 == nil)
            #expect(step.instant.windSpeedPercentile90 == nil)
            for period in [step.next1Hours, step.next6Hours, step.next12Hours].compactMap({ $0 }) {
                #expect(period.probabilityOfPrecipitation == nil)
                #expect(period.probabilityOfThunder == nil)
                #expect(period.precipitationAmountMin == nil)
                #expect(period.precipitationAmountMax == nil)
                #expect(period.symbolConfidence == nil)
            }
        }
    }

    @Test(arguments: ["oslo", "prague", "longyearbyen"])
    func lastStepsLackPeriods(place: String) throws {
        let last = try forecast(place).steps.suffix(3)
        let shape = last.map { [$0.next1Hours != nil, $0.next6Hours != nil, $0.next12Hours != nil] }
        #expect(shape == [[false, true, true], [false, true, false], [false, false, false]])
    }
}

private extension Mirror {
    var numbers: [Double] {
        children.compactMap { $0.value as? Double }
    }
}
