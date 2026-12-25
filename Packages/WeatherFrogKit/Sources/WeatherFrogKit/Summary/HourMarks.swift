import Foundation

/// What one hour of a strip carries besides its time.
public struct HourMark: Sendable, Hashable, Identifiable {
    public let date: Date
    public let showsFigure: Bool
    public let showsSymbol: Bool

    public var id: Date { date }

    /// A figure shown longer than this, such as "-14°", needs the room of its neighbours.
    private static let shortFigure = 3
    /// A figure is repeated after this long, even when it has not changed.
    private static let repeatAfter = 6 * LocalHours.length

    /// One mark per hour from the running one on, in order. `figure` gives the temperature as shown.
    public static func marks(
        for hours: [HourForecast], timeZone: TimeZone, now: Date, figure: (HourForecast) -> String
    ) -> [HourMark] {
        let hours = LocalHours.upcoming(hours, at: now)
        let figures = hours.map(figure)
        // These never give way: the running hour, and the warmest and coldest of each day.
        let fixed = extremes(of: hours, calendar: LocalHours.calendar(timeZone)).union(hours.indices.prefix(1))
        func isLong(_ index: Int) -> Bool { figures[index].count > shortFigure }
        func isNews(_ index: Int, after last: Int?) -> Bool {
            guard let last else { return true }
            return figures[index] != figures[last]
                || hours[index].date.timeIntervalSince(hours[last].date) >= repeatAfter
        }

        var shown: [Int] = []
        for index in hours.indices {
            if !fixed.contains(index) {
                guard isNews(index, after: shown.last) else { continue }
                // The warmest or coldest hour that comes next keeps its room.
                if fixed.contains(index + 1), isLong(index) || isLong(index + 1) { continue }
                if let last = shown.last, last == index - 1, isLong(last) || isLong(index) {
                    // The neighbour of a long figure gives way. Of two long ones the earlier stays.
                    // A short one stays if the long one would only repeat the figure before it.
                    guard !isLong(last), !fixed.contains(last), isNews(index, after: shown.dropLast().last)
                    else { continue }
                    shown.removeLast()
                }
            }
            shown.append(index)
        }

        let figured = Set(shown)
        return hours.indices.map { index in
            HourMark(
                date: hours[index].date, showsFigure: figured.contains(index),
                showsSymbol: index == 0 || hours[index].symbolName != hours[index - 1].symbolName)
        }
    }

    /// The warmest and coldest hour of every local day with more than five hours.
    private static func extremes(of hours: [HourForecast], calendar: Calendar) -> Set<Int> {
        let days = Dictionary(grouping: hours.indices) { calendar.startOfDay(for: hours[$0].date) }
        var result = Set<Int>()
        for indices in days.values where indices.count > 5 {
            let temperatures = indices.map { hours[$0].temperature }
            for extreme in [temperatures.max(), temperatures.min()].compactMap(\.self) {
                let equals = indices.filter { hours[$0].temperature == extreme }
                // A run carried over from the day before does not begin here.
                let start = equals.first { $0 == 0 || hours[$0 - 1].temperature != extreme }
                if let index = start ?? equals.first { result.insert(index) }
            }
        }
        return result
    }
}
