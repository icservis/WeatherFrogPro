import Foundation
@testable import WeatherFrogKit

/// One hour as an alert sees it.
func alertHour(
    _ date: Date, condition: WeatherCondition = .cloudy, kind: PrecipitationKind = .none, chance: Double = 0,
    amount: Double = 0, snowfall: Double = 0, wind: Double = 3, gust: Double? = nil
) -> HourForecast {
    HourForecast(
        date: date, condition: condition, symbolName: "cloud", isDaylight: true, temperature: 5, feelsLike: 5,
        dewPoint: 0, precipitation: kind, precipitationChance: chance, precipitationAmount: amount,
        snowfall: snowfall, humidity: 0.7, pressure: 1012, cloudCover: 1, visibility: 10_000, uvIndex: 0,
        wind: Wind(speed: wind, gust: gust, direction: 270))
}

func rainHour(_ date: Date, amount: Double = 1, condition: WeatherCondition = .rain) -> HourForecast {
    alertHour(date, condition: condition, kind: .rain, chance: 0.8, amount: amount)
}

/// Dry hours from `start`, but rain of the given amounts at the given indices.
func rain(from start: Date, count: Int = 24, _ amounts: [Int: Double]) -> [HourForecast] {
    madeHours(from: start, count: count) { index, date in
        amounts[index].map { rainHour(date, amount: $0) } ?? alertHour(date)
    }
}

func madeWarning(
    _ summary: String = "Vysoké teploty", region: String? = "Praha",
    severity: OfficialWarning.Severity = .moderate, link: String = "a"
) -> OfficialWarning {
    OfficialWarning(
        agency: "Sample Agency", summary: summary, region: region, severity: severity,
        detailsURL: URL(string: "https://example.com/\(link)")!)
}

func alertForecast(
    _ hours: [HourForecast]?, warnings: [OfficialWarning] = [], coverage: WarningReport.Coverage = .available,
    place: Coordinate? = nil, at date: Date, lifetime: TimeInterval = 24 * 3600
) throws -> Forecast {
    let expires = date.addingTimeInterval(lifetime)
    return Forecast(
        place: try place ?? Places.prague(), fetchedAt: date, current: nil,
        hours: hours.map { Expiring($0, expires: expires) }, days: nil,
        warnings: Expiring(WarningReport(coverage: coverage, warnings: warnings), expires: expires))
}

/// A person whose phone looks at the forecast again and again.
struct Phone {
    var record = AlertRecord()
    var place = "here"

    mutating func look(_ forecast: Forecast, at now: Date, mayOutlive: Bool = false) throws -> AlertPlan {
        let plan = AlertPlan(
            forecast: forecast, place: place, now: now, record: record, mayOutliveForecast: mayOutlive)
        // As it is saved and read again.
        record = try JSONDecoder().decode(AlertRecord.self, from: JSONEncoder().encode(plan.record))
        return plan
    }
}
