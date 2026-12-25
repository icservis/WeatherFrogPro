import Foundation
import Testing
@testable import WeatherFrogKit

/// Hours from `start` on, wet at the given indices.
func rainyHours(
    from start: Date, count: Int, wet: Set<Int> = [], temperature: (Int) -> Double = { _ in 10 }
) -> [HourForecast] {
    madeHours(from: start, count: count) {
        madeHour($1, temperature: temperature($0), chance: wet.contains($0) ? 0.8 : 0, amount: wet.contains($0) ? 1 : 0)
    }
}

/// A headline that comes from an observation, not from an hour.
func observed(_ condition: WeatherCondition, temperature: Double = 10, at date: Date) throws -> Headline {
    let current = CurrentWeather(
        date: date, condition: condition, symbolName: "cloud", isDaylight: true, temperature: temperature,
        feelsLike: temperature, dewPoint: 0, humidity: 0.5, pressure: 1000, cloudCover: 0.5, visibility: 1000,
        uvIndex: 0, wind: Wind(speed: 1, gust: nil, direction: 0))
    let forecast = Forecast(
        place: try Places.prague(), fetchedAt: date,
        current: Expiring(current, expires: date.addingTimeInterval(60)),
        hours: nil, days: nil, warnings: nil)
    return try #require(forecast.headline(at: date))
}

func dayWithHigh(_ date: Date, _ high: Double, low: Double = 0, condition: WeatherCondition = .clear) -> DayForecast {
    DayForecast(
        date: date, condition: condition, symbolName: "sun.max", high: high, low: low, precipitation: .none,
        precipitationChance: 0, precipitationAmount: 0, snowfall: 0, uvIndex: 2,
        wind: Wind(speed: 3, gust: nil, direction: 90),
        sun: SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: nil, dusk: nil))
}

func format(_ locale: String) -> WeatherFormat {
    WeatherFormat(locale: Locale(identifier: locale))
}
