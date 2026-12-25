#if DEBUG
import Foundation

/// The mood one place gets in place of the usual sample, with the zone its days are counted in.
public struct SampleSpot: Sendable, Hashable {
    public let mood: SampleMood
    public let timeZone: TimeZone

    public init(mood: SampleMood, timeZone: TimeZone) {
        self.mood = mood
        self.timeZone = timeZone
    }
}

/// Made-up weather for previews, tests and a build that may not use WeatherKit yet.
/// Written by hand: no answer from Apple is saved in this public repository.
public struct SampleWeatherSource: WeatherSource {
    private let failure: ForecastError?
    private let lifetime: TimeInterval
    private let delay: TimeInterval
    private let moods: [Coordinate: SampleSpot]
    private let everywhere: SampleMood?
    private let now: @Sendable () -> Date

    /// - Parameters:
    ///   - delay: how long every forecast takes, for looking at a slow service.
    ///   - moods: places with a mood of their own. A `Coordinate` is rounded to hundredths of a
    ///     degree, so places match here as they do in the store.
    ///   - everywhere: the mood of every other place, its days counted by the longitude.
    public init(
        failure: ForecastError? = nil,
        lifetime: TimeInterval = 60 * 60,
        delay: TimeInterval = 0,
        moods: [Coordinate: SampleSpot] = [:],
        everywhere: SampleMood? = nil,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.failure = failure
        self.lifetime = lifetime
        self.delay = delay
        self.moods = moods
        self.everywhere = everywhere
        self.now = now
    }

    public func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        if delay > 0 {
            do { try await Task.sleep(for: .seconds(delay)) } catch { throw .cancelled }
        }
        if let failure { throw failure }
        if let spot = moods[place] {
            return .sample(spot.mood, at: place, date: now(), timeZone: spot.timeZone, lifetime: lifetime)
        }
        if let everywhere {
            let zone = TimeZone(secondsFromGMT: Int((place.longitude / 15).rounded()) * 3600) ?? .gmt
            return .sample(everywhere, at: place, date: now(), timeZone: zone, lifetime: lifetime)
        }
        return .sample(at: place, date: now(), lifetime: lifetime)
    }

    public func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}

extension Forecast {
    /// Rain in the evening, snow where it is colder, and a sun that stays down in the far north.
    public static func sample(at place: Coordinate, date: Date, lifetime: TimeInterval = 60 * 60) -> Forecast {
        let expires = date.addingTimeInterval(lifetime)
        let hour: TimeInterval = 60 * 60
        let firstHour = Date(timeIntervalSinceReferenceDate:
            (date.timeIntervalSinceReferenceDate / hour).rounded(.down) * hour)
        // Midnight by the sun at the place, which is close enough to its clock that the days and
        // the sun's times fall where they should.
        let offset = (place.longitude / 15).rounded() * hour
        let dayStart = Date(timeIntervalSinceReferenceDate:
            ((date.timeIntervalSinceReferenceDate + offset) / (24 * hour)).rounded(.down) * 24 * hour - offset)
        let isPolar = place.latitude > 70
        let base = 8 - max(0, place.latitude - 50) * 0.6

        let hours = (0..<240).map { index -> HourForecast in
            let start = firstHour.addingTimeInterval(Double(index) * hour)
            let clock = Int(start.timeIntervalSince(dayStart) / hour) % 24
            let isDaylight = !isPolar && (7..<15).contains(clock)
            let temperature = base + (isDaylight ? 2 : -1) - Double(index / 24) * 0.5
            let isWet = (17..<22).contains(clock)
            let isSnow = isWet && temperature < 1
            let condition: WeatherCondition = isSnow ? .snow : isWet ? .rain : isDaylight ? .partlyCloudy : .cloudy
            return HourForecast(
                date: start, condition: condition,
                symbolName: isSnow ? "cloud.snow" : isWet ? "cloud.rain" : isDaylight ? "cloud.sun" : "cloud",
                isDaylight: isDaylight, temperature: temperature, feelsLike: temperature - 3,
                dewPoint: temperature - 3,
                precipitation: isSnow ? .snow : isWet ? .rain : .none,
                precipitationChance: isWet ? 0.7 : isDaylight ? 0.1 : 0.03, precipitationAmount: isWet ? 1.2 : 0,
                snowfall: isSnow ? 12 : 0, humidity: 0.8, pressure: 1015, cloudCover: isWet ? 1 : 0.5,
                visibility: isWet ? 6_000 : 20_000, uvIndex: isDaylight ? 1 : 0,
                wind: Wind(speed: 4.5, gust: isWet ? 9 : nil, direction: 260))
        }

        let days = (0..<10).map { index -> DayForecast in
            let start = dayStart.addingTimeInterval(Double(index) * 24 * hour)
            func at(_ clock: Double) -> Date { start.addingTimeInterval(clock * hour) }
            let high = base + 2 - Double(index) * 0.5
            let isSnow = high < 2
            return DayForecast(
                date: start, condition: isSnow ? .snow : .rain, symbolName: isSnow ? "cloud.snow" : "cloud.rain",
                high: high, low: high - 3, precipitation: isSnow ? .snow : .rain, precipitationChance: 0.7,
                precipitationAmount: 6, snowfall: isSnow ? 60 : 0, uvIndex: isPolar ? 0 : 1,
                wind: Wind(speed: 4.5, gust: 9, direction: 260),
                sun: isPolar
                    ? SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: nil, dusk: nil)
                    : SunTimes(dawn: at(6.4), sunrise: at(7), noon: at(11), sunset: at(15), dusk: at(15.6)))
        }

        let first = hours[0]
        let current = CurrentWeather(
            date: date, condition: first.condition, symbolName: first.symbolName, isDaylight: first.isDaylight,
            temperature: first.temperature, feelsLike: first.feelsLike, dewPoint: first.dewPoint,
            humidity: first.humidity, pressure: first.pressure, cloudCover: first.cloudCover,
            visibility: first.visibility, uvIndex: first.uvIndex, wind: first.wind)
        let warnings = isPolar
            ? WarningReport(coverage: .available, warnings: [
                OfficialWarning(
                    agency: "Sample Weather Service", summary: "Sample warning: strong wind", region: "Sample region",
                    severity: .moderate, detailsURL: URL(string: "https://example.com/sample-warning")!)])
            : WarningReport(coverage: .unsupported, warnings: [])

        return Forecast(
            place: place, fetchedAt: date,
            current: Expiring(current, expires: expires), hours: Expiring(hours, expires: expires),
            days: Expiring(days, expires: expires), warnings: Expiring(warnings, expires: expires))
    }
}
#endif
