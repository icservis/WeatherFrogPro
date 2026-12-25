import Foundation
import WeatherKit

/// WeatherKit's records into ours. Its types have no public initialisers,
/// so anything worth testing lives in `Metric` or in the enum mappings.
enum WeatherKitMapping {
    static func current(_ now: WeatherKit.CurrentWeather) -> CurrentWeather {
        CurrentWeather(
            date: now.date,
            condition: condition(now.condition),
            symbolName: now.symbolName,
            isDaylight: now.isDaylight,
            temperature: Metric.celsius(now.temperature),
            feelsLike: Metric.celsius(now.apparentTemperature),
            dewPoint: Metric.celsius(now.dewPoint),
            humidity: now.humidity,
            pressure: Metric.hectopascals(now.pressure),
            cloudCover: now.cloudCover,
            visibility: Metric.metres(now.visibility),
            uvIndex: now.uvIndex.value,
            wind: wind(now.wind))
    }

    static func hour(_ hour: HourWeather) -> HourForecast {
        HourForecast(
            date: hour.date,
            condition: condition(hour.condition),
            symbolName: hour.symbolName,
            isDaylight: hour.isDaylight,
            temperature: Metric.celsius(hour.temperature),
            feelsLike: Metric.celsius(hour.apparentTemperature),
            dewPoint: Metric.celsius(hour.dewPoint),
            precipitation: precipitation(hour.precipitation),
            precipitationChance: hour.precipitationChance,
            // Liquid equivalent of everything that falls.
            precipitationAmount: Metric.millimetres(hour.precipitationAmount),
            // Depth of snow.
            snowfall: Metric.millimetres(hour.snowfallAmount),
            humidity: hour.humidity,
            pressure: Metric.hectopascals(hour.pressure),
            cloudCover: hour.cloudCover,
            visibility: Metric.metres(hour.visibility),
            uvIndex: hour.uvIndex.value,
            wind: wind(hour.wind))
    }

    static func day(_ day: DayWeather) -> DayForecast {
        let amounts = day.precipitationAmountByType
        return DayForecast(
            date: day.date,
            condition: condition(day.condition),
            symbolName: day.symbolName,
            high: Metric.celsius(day.highTemperature),
            low: Metric.celsius(day.lowTemperature),
            precipitation: precipitation(day.precipitation),
            precipitationChance: day.precipitationChance,
            precipitationAmount: Metric.millimetres(amounts.precipitation),
            snowfall: Metric.millimetres(amounts.snowfallAmount.amount),
            uvIndex: day.uvIndex.value,
            wind: wind(day.wind),
            sun: SunTimes(
                dawn: day.sun.civilDawn, sunrise: day.sun.sunrise, noon: day.sun.solarNoon,
                sunset: day.sun.sunset, dusk: day.sun.civilDusk))
    }

    /// The text is passed on unaltered.
    static func warning(_ alert: WeatherKit.WeatherAlert) -> OfficialWarning {
        OfficialWarning(
            agency: alert.source,
            summary: alert.summary,
            region: alert.region,
            severity: severity(alert.severity),
            detailsURL: alert.detailsURL)
    }

    private static func wind(_ wind: WeatherKit.Wind) -> Wind {
        Metric.wind(speed: wind.speed, gust: wind.gust, direction: wind.direction)
    }
}
