import Foundation

/// A part of a day still to come, with the day it belongs to.
public struct UpcomingPart: Sendable, Hashable, Identifiable {
    /// Local midnight at the start of the day.
    public let day: Date
    public let part: DayPart

    public var id: String { "\(day.timeIntervalSinceReferenceDate) \(part.name.rawValue)" }

    /// The next morning, day and evening parts from `now` on that have hours, the running one included.
    public static func next(
        _ count: Int = 3, hours: [HourForecast], timeZone: TimeZone, now: Date
    ) -> [UpcomingPart] {
        let calendar = LocalHours.calendar(timeZone)
        let upcoming = LocalHours.upcoming(hours, at: now)
        guard let last = upcoming.last else { return [] }
        var result: [UpcomingPart] = []
        var day = calendar.startOfDay(for: now)
        while result.count < count, day <= last.date {
            result += DayPart.parts(of: day, hours: upcoming, timeZone: timeZone, now: now)
                .map { UpcomingPart(day: day, part: $0) }
            day = LocalHours.day(of: day, in: calendar).end
        }
        return Array(result.prefix(max(count, 0)))
    }
}
