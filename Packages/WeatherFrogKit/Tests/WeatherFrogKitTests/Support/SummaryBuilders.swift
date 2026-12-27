import Foundation
import Testing
@testable import WeatherFrogKit

/// Local time in one zone, for writing forecasts by hand.
struct TestZone: Sendable, CustomTestStringConvertible {
    let timeZone: TimeZone
    private let calendar: Calendar

    var testDescription: String { timeZone.identifier }

    init(_ identifier: String) throws {
        timeZone = try #require(TimeZone(identifier: identifier))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    /// The given local time in 2026. A day of 0 or 32 rolls over into the neighbouring month.
    func at(_ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) throws -> Date {
        try #require(calendar.date(from: DateComponents(
            year: 2026, month: month, day: day, hour: hour, minute: minute)))
    }

    func clock(_ date: Date) -> Int { calendar.component(.hour, from: date) }
}

/// One hour with dull weather; each test sets only what it is about.
func madeHour(
    _ date: Date, temperature: Double = 10, condition: WeatherCondition = .cloudy, symbol: String = "cloud",
    daylight: Bool = true, kind: PrecipitationKind = .none, chance: Double = 0, amount: Double = 0,
    snowfall: Double = 0, windSpeed: Double = 3
) -> HourForecast {
    HourForecast(
        date: date, condition: condition, symbolName: symbol, isDaylight: daylight,
        temperature: temperature, feelsLike: temperature - 2, dewPoint: temperature - 5, precipitation: kind,
        precipitationChance: chance, precipitationAmount: amount, snowfall: snowfall,
        humidity: 0.7, pressure: 1012, cloudCover: 0.5, visibility: 10_000, uvIndex: 2,
        wind: Wind(speed: windSpeed, gust: nil, direction: 90))
}

/// Consecutive hours from `start`; `change` shapes the hour with the given index.
func madeHours(
    from start: Date, count: Int, change: (Int, Date) -> HourForecast = { madeHour($1) }
) -> [HourForecast] {
    (0..<count).map { change($0, start.addingTimeInterval(Double($0) * 3600)) }
}

func madeDay(
    _ date: Date, sunrise: Date? = nil, sunset: Date? = nil, condition: WeatherCondition = .cloudy,
    symbol: String = "cloud", chance: Double = 0, amount: Double = 0
) -> DayForecast {
    DayForecast(
        date: date, condition: condition, symbolName: symbol, high: 12, low: 5, precipitation: .none,
        precipitationChance: chance, precipitationAmount: amount, snowfall: 0, uvIndex: 2,
        wind: Wind(speed: 3, gust: nil, direction: 90),
        sun: SunTimes(dawn: nil, sunrise: sunrise, noon: nil, sunset: sunset, dusk: nil))
}
