import Foundation

/// What the top of the screen shows: the current weather while it lasts, then the running hour.
public struct Headline: Sendable, Hashable {
    /// Which data it came from, so the screen can say how old or how rough it is.
    public enum Source: Sendable, Hashable {
        /// An observation of the time given.
        case current(Date)
        /// The forecast for the hour starting at the time given.
        case hour(Date)
    }

    public let source: Source
    public let condition: WeatherCondition
    public let symbolName: String
    public let isDaylight: Bool
    public let temperature: Double
    public let feelsLike: Double
    public let dewPoint: Double
    public let humidity: Double
    public let pressure: Double
    public let visibility: Double
    public let uvIndex: Int
    public let wind: Wind

    private init(_ current: CurrentWeather) {
        source = .current(current.date)
        condition = current.condition
        symbolName = current.symbolName
        isDaylight = current.isDaylight
        temperature = current.temperature
        feelsLike = current.feelsLike
        dewPoint = current.dewPoint
        humidity = current.humidity
        pressure = current.pressure
        visibility = current.visibility
        uvIndex = current.uvIndex
        wind = current.wind
    }

    private init(_ hour: HourForecast) {
        source = .hour(hour.date)
        condition = hour.condition
        symbolName = hour.symbolName
        isDaylight = hour.isDaylight
        temperature = hour.temperature
        feelsLike = hour.feelsLike
        dewPoint = hour.dewPoint
        humidity = hour.humidity
        pressure = hour.pressure
        visibility = hour.visibility
        uvIndex = hour.uvIndex
        wind = hour.wind
    }

    fileprivate static func make(from forecast: Forecast, at date: Date) -> Headline? {
        if let current = forecast.current, !current.isExpired(at: date) { return Headline(current.value) }
        guard let hours = forecast.hours, !hours.isExpired(at: date) else { return nil }
        return LocalHours.upcoming(hours.value, at: date).first
            .flatMap { $0.date <= date ? Headline($0) : nil }
    }
}

extension Forecast {
    /// `nil` when neither unexpired current weather nor an unexpired hour covers `date`.
    public func headline(at date: Date) -> Headline? { Headline.make(from: self, at: date) }

    /// The hours with what is measured in the running one, as long as that lasts: what stands under "Now" is what
    /// the headline says.
    public func measuredHours(at date: Date) -> [HourForecast] {
        let hours = hours?.value ?? []
        guard let current, !current.isExpired(at: date) else { return hours }
        return hours.map { hour in
            hour.date <= date && date < LocalHours.end(of: hour) ? hour.measured(current.value) : hour
        }
    }

    /// The same with a high and a low of today that hold what the headline says.
    public func holdingHeadline(at date: Date, timeZone: TimeZone) -> Forecast {
        guard let days, let now = headline(at: date)?.temperature else { return self }
        let calendar = LocalHours.calendar(timeZone)
        let held = days.value.map { calendar.isDate($0.date, inSameDayAs: date) ? $0.reaching(now) : $0 }
        return Forecast(
            place: place, fetchedAt: fetchedAt, current: current, hours: hours,
            days: Expiring(held, expires: days.expires), warnings: warnings)
    }
}

extension DayForecast {
    fileprivate func reaching(_ temperature: Double) -> DayForecast {
        guard temperature > high || temperature < low else { return self }
        return DayForecast(
            date: date, condition: condition, symbolName: symbolName, high: max(high, temperature),
            low: min(low, temperature), precipitation: precipitation, precipitationChance: precipitationChance,
            precipitationAmount: precipitationAmount, snowfall: snowfall, uvIndex: uvIndex, wind: wind, sun: sun)
    }
}

extension HourForecast {
    /// Rain and snow stay those of the forecast: nobody measures them.
    fileprivate func measured(_ current: CurrentWeather) -> HourForecast {
        HourForecast(
            date: date, condition: current.condition, symbolName: current.symbolName, isDaylight: current.isDaylight,
            temperature: current.temperature, feelsLike: current.feelsLike, dewPoint: current.dewPoint,
            precipitation: precipitation, precipitationChance: precipitationChance,
            precipitationAmount: precipitationAmount, snowfall: snowfall, humidity: current.humidity,
            pressure: current.pressure, cloudCover: current.cloudCover, visibility: current.visibility,
            uvIndex: current.uvIndex, wind: current.wind)
    }
}
