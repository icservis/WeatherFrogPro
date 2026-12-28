import Foundation

/// What a widget shows from now on, and when it wants to be asked again.
///
/// When no new forecast replaces it, the timeline goes on with the hours and days of the old one for as long as
/// `carry` says, and tells when that was made. The last entry says that there is none.
public struct WidgetTimeline: Sendable, Hashable {
    public struct Entry: Sendable, Hashable {
        public let date: Date
        /// The parts still valid then or carried on, or `nil` for "no forecast". What is carried says that it expires
        /// when the carrying ends.
        public let forecast: Forecast?
        /// When the forecast was made, once any part of it is shown past its own expiry. `nil` while all is valid.
        public let madeAt: Date?
    }

    /// The one switch for an open legal question: may a widget ask for the next forecast while the old one is
    /// still valid? Clause 1.6 of the WeatherKit terms names pre-fetched data. Our reading is that this is
    /// allowed, because the new forecast is shown at once and replaces the old one. Switched off, the frog
    /// sleeps from the expiry until the new forecast has come.
    public static let mayAskBeforeExpiry = true

    /// How long after its fetch a widget may go on with the hours and days of the last forecast, though they expire
    /// after an hour. 0 switches it off, and the frog sleeps from the expiry on.
    ///
    /// The owner decided it on 2026-12-28: the system hardly reloads a widget at night, and the hours forecast for the
    /// night are of more use then than a sleeping frog. The widget says when they were made, and the first new
    /// forecast replaces them. Clause 1.6 of the WeatherKit terms allows storing only for a while, and whether twelve
    /// hours are one is as open a question as that above. The app itself never shows an expired part.
    public static let carry: TimeInterval = 12 * 60 * 60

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

    /// - Parameters:
    ///   - forecast: the answer, or the last forecast when that has no hours. It may have expired.
    ///   - failures: how many times in a row no forecast has come, this time included.
    public init(
        place: Place, forecast: Forecast?, now: Date, failures: Int, carry: TimeInterval = WidgetTimeline.carry,
        mayAskBeforeExpiry: Bool = WidgetTimeline.mayAskBeforeExpiry
    ) {
        let timeZone = place.timeZone(startOfDay: forecast?.days?.value.first?.date)
        self.timeZone = timeZone
        let carried = forecast?.carried(for: carry, at: now)
        if let forecast, let carried, let end = carried.hours?.expires, end > now {
            // Where a part begins to be carried the picture changes, and where it ends as well.
            entries = Self.dates([forecast, carried], from: now, to: end, in: LocalHours.calendar(timeZone))
                .map { Self.entry(forecast, carried: carried, at: $0) }
        } else {
            entries = [Entry(date: now, forecast: nil, madeAt: nil)]
        }

        // Of the hours as they came. Those that are carried on are no reason to ask later.
        let expiry = forecast?.hours?.expires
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
        _ forecasts: [Forecast], from now: Date, to end: Date, in calendar: Calendar
    ) -> [Date] {
        var dates: Set<Date> = [now, end]
        for hour in forecasts.first?.hours?.value ?? [] {
            // The end counts too: the hour after it may be missing.
            dates.insert(hour.date)
            dates.insert(LocalHours.end(of: hour))
        }
        // Some places are half an hour off, and there the new day begins in the middle of an hour.
        var midnight = LocalHours.day(of: now, in: calendar).end
        while midnight < end {
            dates.insert(midnight)
            midnight = LocalHours.day(of: midnight, in: calendar).end
        }
        // Even where the hour seems to say the same: another unit, the sky or the outlook may tell them apart.
        for forecast in forecasts {
            if let hours = forecast.hours { dates.insert(hours.expires) }
            if let current = forecast.current { dates.insert(current.expires) }
            if let days = forecast.days { dates.insert(days.expires) }
            if let report = forecast.warnings, !report.value.warnings.isEmpty { dates.insert(report.expires) }
        }
        return dates.filter { $0 >= now && $0 <= end }.sorted()
    }

    /// Without hours, or without anything for this moment, there is nothing to show.
    private static func entry(_ forecast: Forecast, carried: Forecast, at date: Date) -> Entry {
        guard let rest = carried.unexpired(at: date), rest.hours != nil, rest.headline(at: date) != nil else {
            return Entry(date: date, forecast: nil, madeAt: nil)
        }
        let own = forecast.unexpired(at: date)
        let isOld = own?.hours == nil || own?.days == nil && rest.days != nil
        return Entry(date: date, forecast: rest, madeAt: isOld ? forecast.fetchedAt : nil)
    }
}
