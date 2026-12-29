import Foundation
import WeatherFrogKit

/// When one leaves and when one arrives, with the day, each by the clock at its place.
struct RoadTimes: Sendable, Hashable {
    /// Always with its day.
    let leaving: String
    /// With its day only when that is another one.
    let arriving: String

    init(_ drive: RoadDrive, now: Date, format: WeatherFormat) {
        func time(_ stop: RoadStop?) -> (day: DateComponents, name: String, text: String) {
            guard let stop else { return (DateComponents(), "", "") }
            let date = Self.roughly(drive.trip.arrival(at: stop.share))
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = stop.timeZone
            return (
                calendar.dateComponents([.year, .month, .day], from: date),
                Self.day(date, now: now, calendar: calendar), drive.trip.time(at: stop, format))
        }
        let start = time(drive.trip.stops.first), end = time(drive.trip.stops.last)
        leaving = "\(start.name) \(start.text)"
        arriving = start.day == end.day ? end.text : "\(end.name) \(end.text)"
    }

    /// In steps of five minutes, as every time of the drive is written. Leaving at 23:58 is written as midnight, and
    /// its day has to be that of the midnight.
    static func roughly(_ date: Date) -> Date {
        let step: TimeInterval = 5 * 60
        return Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded() * step)
    }

    /// "Today", "Tomorrow", else the short day.
    private static func day(_ date: Date, now: Date, calendar: Calendar) -> String {
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if days == 1 { return String(localized: "Tomorrow", comment: "Over the parts of the next day.") }
        guard days >= 7 else { return DayName.shortText(date, now: now, timeZone: calendar.timeZone) }
        // The forecast reaches beyond a week, where the weekday alone would be an earlier day.
        var style = Date.FormatStyle.inZone(calendar.timeZone).weekday(.abbreviated).day()
        style.capitalizationContext = .beginningOfSentence
        return date.formatted(style)
    }
}
