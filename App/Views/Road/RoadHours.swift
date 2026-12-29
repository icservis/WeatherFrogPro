import Foundation

/// The sixteen hours of a day that the slider for leaving shows, by the clock of the start.
///
/// Its places are shares of these hours as they pass. On a day with 23 or 25 hours the marks move, not the time.
struct RoadHours: Sendable, Hashable {
    struct Mark: Sendable, Hashable {
        /// By the clock, from 0 to 24.
        let hour: Int
        let share: Double
    }

    let zone: TimeZone
    /// The first and the last moment on the slider.
    let dates: ClosedRange<Date>
    let marks: [Mark]

    static let step: TimeInterval = 15 * 60
    private static let count = 16
    /// From 5 to 21, unless the time is before or after.
    private static let usualFirst = 5

    init(showing date: Date, in zone: TimeZone) {
        self.zone = zone
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = calendar.startOfDay(for: date)
        func moment(_ hour: Int) -> Date {
            if hour == 0 { return day }
            if hour == 24, let next = calendar.date(byAdding: .day, value: 1, to: day) {
                return calendar.startOfDay(for: next)
            }
            return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
                ?? day.addingTimeInterval(Double(hour) * 3600)
        }
        let usual = moment(Self.usualFirst)...moment(Self.usualFirst + Self.count)
        let first = usual.contains(date) ? Self.usualFirst : date < usual.lowerBound ? 0 : 24 - Self.count
        let dates = moment(first)...moment(first + Self.count)
        self.dates = dates
        let length = dates.upperBound.timeIntervalSince(dates.lowerBound)
        marks = stride(from: first, through: first + Self.count, by: 2).compactMap { hour in
            let moment = moment(hour)
            // In spring one hour is not there.
            guard calendar.component(.hour, from: moment) == hour % 24 else { return nil }
            return Mark(hour: hour, share: moment.timeIntervalSince(dates.lowerBound) / length)
        }
    }

    /// The same hours as long as they hold the time, else others. Not to be asked while a finger slides.
    func showing(_ date: Date) -> RoadHours { dates.contains(date) ? self : RoadHours(showing: date, in: zone) }

    /// Where a time stands, from 0 to 1.
    func share(of date: Date) -> Double {
        min(1, max(0, date.timeIntervalSince(dates.lowerBound) / length))
    }

    /// The time at a place on the slider, in steps, and never one that cannot be chosen.
    func date(at share: Double, within leaving: ClosedRange<Date>) -> Date {
        let steps = (min(1, max(0, share)) * length / Self.step).rounded()
        return Self.held(dates.lowerBound.addingTimeInterval(steps * Self.step), within: leaving)
    }

    /// What can be chosen on the slider. Before it is what is over today, after it the forecast does not reach.
    /// `nil` when all of it is one or the other.
    func open(within leaving: ClosedRange<Date>) -> ClosedRange<Double>? {
        leaving.overlaps(dates) ? share(of: leaving.lowerBound)...share(of: leaving.upperBound) : nil
    }

    /// Some steps earlier or later than a time, for who cannot slide. From a time between two steps to the next one.
    func date(_ steps: Int, stepsFrom date: Date, within leaving: ClosedRange<Date>) -> Date {
        let now = date.timeIntervalSince(dates.lowerBound) / Self.step
        let next = steps > 0 ? now.rounded(.down) : now.rounded(.up)
        return Self.held(
            dates.lowerBound.addingTimeInterval((next + Double(steps)) * Self.step), within: leaving)
    }

    private var length: TimeInterval { dates.upperBound.timeIntervalSince(dates.lowerBound) }

    private static func held(_ date: Date, within leaving: ClosedRange<Date>) -> Date {
        min(leaving.upperBound, max(leaving.lowerBound, date))
    }
}
