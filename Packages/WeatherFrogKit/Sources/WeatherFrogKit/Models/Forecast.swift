import Foundation

/// Everything known about the weather at one place. App, widgets, frog and alerts use only this,
/// never the types of the service it came from.
///
/// Units everywhere: °C, m/s, mm, hPa, metres, degrees. Shares such as humidity run from 0 to 1.
public struct Forecast: Sendable, Hashable, Codable {
    public let place: Coordinate
    public let fetchedAt: Date
    /// A part is `nil` once it has expired.
    public let current: Expiring<CurrentWeather>?
    public let hours: Expiring<[HourForecast]>?
    public let days: Expiring<[DayForecast]>?
    public let warnings: Expiring<WarningReport>?

    public init(
        place: Coordinate,
        fetchedAt: Date,
        current: Expiring<CurrentWeather>?,
        hours: Expiring<[HourForecast]>?,
        days: Expiring<[DayForecast]>?,
        warnings: Expiring<WarningReport>?
    ) {
        self.place = place
        self.fetchedAt = fetchedAt
        self.current = current
        self.hours = hours
        self.days = days
        self.warnings = warnings
    }

    /// The parts that have not expired, or `nil` when none is left.
    public func unexpired(at date: Date) -> Forecast? {
        func keep<Value>(_ part: Expiring<Value>?) -> Expiring<Value>? {
            part.flatMap { $0.isExpired(at: date) ? nil : $0 }
        }
        let rest = Forecast(
            place: place, fetchedAt: fetchedAt,
            current: keep(current), hours: keep(hours), days: keep(days), warnings: keep(warnings))
        return rest.expiryTimes.isEmpty ? nil : rest
    }

    /// Nothing has expired, so there is no reason to ask again.
    public func isComplete(at date: Date) -> Bool {
        let times = expiryTimes
        return times.count == 4 && times.allSatisfy { date < $0 }
    }

    /// When the next part expires.
    public var nextExpiry: Date? { expiryTimes.min() }

    private var expiryTimes: [Date] {
        [current?.expires, hours?.expires, days?.expires, warnings?.expires].compactMap(\.self)
    }
}
