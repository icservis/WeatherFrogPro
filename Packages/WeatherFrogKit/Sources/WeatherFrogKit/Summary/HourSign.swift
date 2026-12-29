import Foundation

extension Forecast {
    /// `measuredHours` with the sign and the name they are shown with, everywhere the same.
    ///
    /// The service calls an hour drizzle for water that is written as zero, while the outlook calls it dry. Such an hour
    /// looks like its clouds instead. The running one stays as the headline says it, and the outlook heeds that.
    public func signedHours(at date: Date, format: WeatherFormat) -> [HourForecast] {
        let hours = measuredHours(at: date)
        // As for `signedDays`.
        if let warnings, !warnings.isExpired(at: date), !warnings.value.warnings.isEmpty { return hours }
        return hours.map { hour in
            hour.date > date && hour.condition.mayBeNothing && format.isZero(hour.precipitationAmount)
                ? hour.lookingDry : hour
        }
    }
}

extension HourForecast {
    /// With the sign and the name of its clouds.
    var lookingDry: HourForecast {
        let (condition, symbol): (WeatherCondition, String) = switch SkyWeather.Cover(cloudCover) {
        // One that is not known is no clear sky.
        case _ where !cloudCover.isFinite: (.cloudy, "cloud")
        case .none: (.clear, isDaylight ? "sun.max" : "moon.stars")
        case .few: (.mostlyClear, isDaylight ? "cloud.sun" : "cloud.moon")
        case .some: (.partlyCloudy, isDaylight ? "cloud.sun" : "cloud.moon")
        case .broken: (.mostlyCloudy, "cloud")
        case .closed: (.cloudy, "cloud")
        }
        return HourForecast(
            date: date, condition: condition, symbolName: symbol, isDaylight: isDaylight, temperature: temperature,
            feelsLike: feelsLike, dewPoint: dewPoint, precipitation: precipitation,
            precipitationChance: precipitationChance, precipitationAmount: precipitationAmount, snowfall: snowfall,
            humidity: humidity, pressure: pressure, cloudCover: cloudCover, visibility: visibility, uvIndex: uvIndex,
            wind: wind)
    }
}
