import Foundation

extension Forecast {
    /// The days with the sign and the name they are shown with, everywhere the same.
    ///
    /// The service calls a day drizzle for water that is written as zero. Such a day looks like most of its hours
    /// still to come instead, with the signs these are shown with.
    public func signedDays(at now: Date, timeZone: TimeZone, format: WeatherFormat) -> [DayForecast] {
        let days = days?.value ?? []
        // A warning names neither its kind nor its days, so with any the days stay as they came.
        if let warnings, !warnings.isExpired(at: now), !warnings.value.warnings.isEmpty { return days }
        let hours = signedHours(at: now, format: format)
        return days.map { day in
            guard day.condition.mayBeNothing, !format.showsRain(day.precipitationAmount) else { return day }
            return day.looking(like: DayPart.hours(of: day.date, in: hours, timeZone: timeZone, now: now))
        }
    }
}

extension WeatherCondition {
    /// Rain or snow that is not worth a word when hardly any of it falls. Storms, hail and ice always are.
    var mayBeNothing: Bool {
        switch self {
        case .drizzle, .rain, .heavyRain, .lightSnow, .snow, .heavySnow: true
        case .freezingRain, .sleet, .hail, .thunderstorm, .severeStorm: false
        case .clear, .mostlyClear, .partlyCloudy, .mostlyCloudy, .cloudy, .fog, .haze, .wind, .heat, .cold, .unknown:
            false
        }
    }
}

extension DayForecast {
    fileprivate func looking(like hours: [HourForecast]) -> DayForecast {
        let counts = Dictionary(grouping: hours, by: \.condition).mapValues(\.count)
        // `max(by:)` keeps the first of equals, which is the earlier one.
        let usual = hours.max { counts[$0.condition, default: 0] < counts[$1.condition, default: 0] }?.condition
        let same = hours.filter { $0.condition == usual }
        // The sign of the day rather than that of the night.
        let sign = same.first(where: \.isDaylight) ?? same.first
        return DayForecast(
            date: date, condition: usual ?? .mostlyCloudy, symbolName: sign?.symbolName ?? "cloud", high: high,
            low: low, precipitation: precipitation, precipitationChance: precipitationChance,
            precipitationAmount: precipitationAmount, snowfall: snowfall, uvIndex: uvIndex, wind: wind, sun: sun)
    }
}
