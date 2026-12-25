import Foundation

/// The rules every summary shares, so that a "day" and a "running hour" mean the same everywhere.
/// Nothing here reads a clock or a locale: time and zone are always handed in.
enum LocalHours {
    static let length: TimeInterval = 60 * 60

    static func calendar(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// The whole local day around `date`, which is 23 or 25 hours long when the clocks change.
    static func day(of date: Date, in calendar: Calendar) -> DateInterval {
        // The Gregorian calendar has a day around every date; the fallback only avoids a force unwrap.
        calendar.dateInterval(of: .day, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: 24 * length)
    }

    /// How many local days `date` lies after the one around `start`. Counted from day start to day start and
    /// rounded, because a day without a midnight begins at 01:00 and the calendar would count one too few.
    static func days(from start: Date, to date: Date, in calendar: Calendar) -> Int {
        let distance = calendar.startOfDay(for: date).timeIntervalSince(calendar.startOfDay(for: start))
        return Int((distance / (24 * length)).rounded())
    }

    static func end(of hour: HourForecast) -> Date { hour.date.addingTimeInterval(length) }

    /// Sorted by time, one entry per start time: of two doubles the first one given wins.
    static func ordered(_ hours: [HourForecast]) -> [HourForecast] {
        var seen = Set<Date>()
        return hours.filter { seen.insert($0.date).inserted }.sorted { $0.date < $1.date }
    }

    /// Ordered hours without those already over at `now`, so the running hour is the first.
    static func upcoming(_ hours: [HourForecast], at now: Date) -> [HourForecast] {
        ordered(hours).filter { end(of: $0) > now }
    }
}
