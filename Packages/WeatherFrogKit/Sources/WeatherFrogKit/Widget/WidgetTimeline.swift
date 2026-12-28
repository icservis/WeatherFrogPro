import Foundation

/// What a widget shows from now on, and when it wants to be asked again.
///
/// The weather of an entry never outlives its forecast: the last entry says that there is none, unless a new
/// forecast has replaced the timeline by then.
public struct WidgetTimeline: Sendable, Hashable {
    public struct Entry: Sendable, Hashable {
        public let date: Date
        /// The parts still valid then, or `nil` for "no valid forecast".
        public let forecast: Forecast?
    }

    /// The one switch for an open legal question: may a widget ask for the next forecast while the old one is
    /// still valid? Clause 1.6 of the WeatherKit terms names pre-fetched data. Our reading is that this is
    /// allowed, because the new forecast is shown at once and replaces the old one. Switched off, the frog
    /// sleeps from the expiry until the new forecast has come.
    public static let mayAskBeforeExpiry = true

    /// How long before the hours expire the next forecast is asked for.
    public static let head: TimeInterval = 10 * 60
    /// The system grants a widget only a few dozen reloads a day.
    public static let shortestPause: TimeInterval = 15 * 60
    /// After the first failure. It doubles with each further one.
    public static let failurePause: TimeInterval = 30 * 60
    /// Failures gather in a night without a network, and the weather has to be back soon after it. The reloads of a
    /// day are enough for one an hour.
    public static let longestPause: TimeInterval = 60 * 60

    /// In order, the first at `now`.
    public let entries: [Entry]
    /// The next reload.
    public let reload: Date
    /// The place's zone for every entry. Worked out once, because the days it comes from may expire first.
    public let timeZone: TimeZone

    /// What to ask `ForecastProvider` for. A reload cannot come sooner than after the shortest pause, so the
    /// hours have to last that long.
    public static func need(
        at now: Date, mayAskBeforeExpiry: Bool = WidgetTimeline.mayAskBeforeExpiry
    ) -> ForecastNeed {
        mayAskBeforeExpiry ? .hoursValid(at: now.addingTimeInterval(shortestPause)) : .hours
    }

    /// Whether the answer to `need` is what was asked for. If not, the service has failed and this is the rest.
    /// - Parameter isNew: the service has just answered. Its hours may last for less time than was asked for,
    ///   which is no failure.
    public static func isAnswered(
        by forecast: Forecast?, isNew: Bool, at now: Date,
        mayAskBeforeExpiry: Bool = WidgetTimeline.mayAskBeforeExpiry
    ) -> Bool {
        let isEnough = isNew || !mayAskBeforeExpiry
        return forecast?.hasHours(at: isEnough ? now : now.addingTimeInterval(shortestPause)) ?? false
    }

    /// - Parameter failures: how many times in a row no forecast has come, this time included.
    public init(
        place: Place, forecast: Forecast?, now: Date, failures: Int,
        mayAskBeforeExpiry: Bool = WidgetTimeline.mayAskBeforeExpiry
    ) {
        let timeZone = place.timeZone(startOfDay: forecast?.days?.value.first?.date)
        self.timeZone = timeZone
        let expiry = forecast?.hours?.expires
        if let forecast, let expiry, expiry > now {
            entries = Self.dates(forecast, from: now, to: expiry, in: LocalHours.calendar(timeZone))
                .map { Entry(date: $0, forecast: Self.shown(forecast, at: $0)) }
        } else {
            entries = [Entry(date: now, forecast: nil)]
        }

        if failures > 0 {
            let doubled = Self.failurePause * Double(1 << min(failures - 1, 10))
            reload = now.addingTimeInterval(min(doubled, Self.longestPause))
        } else {
            let wanted = expiry.map { mayAskBeforeExpiry ? $0.addingTimeInterval(-Self.head) : $0 }
            reload = max(wanted ?? now, now.addingTimeInterval(Self.shortestPause))
        }
    }

    /// Now, every full hour, every midnight, every expiry that changes the picture, and the end.
    private static func dates(
        _ forecast: Forecast, from now: Date, to expiry: Date, in calendar: Calendar
    ) -> [Date] {
        var dates: Set<Date> = [now, expiry]
        for hour in forecast.hours?.value ?? [] {
            // The end counts too: the hour after it may be missing.
            dates.insert(hour.date)
            dates.insert(LocalHours.end(of: hour))
        }
        // Some places are half an hour off, and there the new day begins in the middle of an hour.
        var midnight = LocalHours.day(of: now, in: calendar).end
        while midnight < expiry {
            dates.insert(midnight)
            midnight = LocalHours.day(of: midnight, in: calendar).end
        }
        // Even where the hour seems to say the same: another unit, the sky or the outlook may tell them apart.
        if let current = forecast.current { dates.insert(current.expires) }
        if let days = forecast.days { dates.insert(days.expires) }
        if let report = forecast.warnings, !report.value.warnings.isEmpty { dates.insert(report.expires) }
        return dates.filter { $0 >= now && $0 <= expiry }.sorted()
    }

    /// Without hours, or without anything for this moment, there is nothing to show.
    private static func shown(_ forecast: Forecast, at date: Date) -> Forecast? {
        guard let rest = forecast.unexpired(at: date), rest.hours != nil, rest.headline(at: date) != nil else { return nil }
        return rest
    }
}
