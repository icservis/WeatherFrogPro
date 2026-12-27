import CoreGraphics
import Foundation
import WeatherFrogKit

/// Where everything of the hour strip stands, in points from its upper left corner.
struct HourRun: Sendable, Hashable {
    /// One hour of the strip. The hours are as far apart as their times, so a missing one leaves its room free.
    struct Stop: Sendable, Hashable, Identifiable {
        let hour: HourForecast
        let mark: HourMark
        let x: CGFloat
        /// Where the line passes, half a degree beside the hour's own temperature at most.
        let y: CGFloat
        /// Nothing comes directly before it, so the line begins anew.
        let isStart: Bool

        var id: Date { hour.date }
    }

    /// The hours of one local day.
    struct Day: Sendable, Hashable, Identifiable {
        let date: Date
        let stops: Range<Int>

        var id: Date { date }
    }

    /// What the page needs to know about the part of the strip in view.
    struct Look: Sendable, Hashable {
        var day: Date?
        /// Rain or snow within the next hours, which needs the room under the strip.
        var hasRain = false
    }

    /// How far apart the hours are, how far in the first one stands and what follows the last one.
    struct Grid: Sendable, Hashable {
        var column = HourRun.column
        var lead = HourRun.lead
        var trailing: CGFloat = 40
    }

    /// The upper end of the line and its height, then the tops of the hour labels and of the rain columns, and
    /// the room for the longest of those.
    struct Levels: Sendable, Hashable {
        var top, height, labels, rain, rainRoom: CGFloat
    }

    /// On the phone.
    static let column: CGFloat = 50
    static let lead: CGFloat = 38
    private static let hourLength: TimeInterval = 60 * 60
    private static let count = 72
    /// How far ahead rain opens its room.
    private static let hoursAhead = 6

    let stops: [Stop]
    let days: [Day]
    /// The first hour is the running one.
    let startsNow: Bool
    let grid: Grid
    /// How much larger than at the standard size the texts are.
    let textScale: CGFloat

    /// The upper end of the line and the tops of the hour labels and of the rain columns.
    let top: CGFloat
    let labels: CGFloat
    let rain: CGFloat
    /// The room for the longest rain column.
    let rainRoom: CGFloat
    private let mostRain: Double

    /// - Parameters:
    ///   - isUnderWarning: a warning lies between the strip and the rim, so the strip has to be lower.
    ///   - hasDayLine: the parts of the day below need a line for the name of another day.
    ///   - figure: the temperature as shown.
    init(
        hours: [HourForecast], timeZone: TimeZone, now: Date, textScale: CGFloat = 1, isUnderWarning: Bool = false,
        hasDayLine: Bool = false, figure: (HourForecast) -> String
    ) {
        self.init(
            hours: hours, timeZone: timeZone, now: now, textScale: textScale, grid: Grid(), figure: figure
        ) { temperatures in
            let warmest = temperatures.max() ?? 0
            let coldest = temperatures.min() ?? 0
            let spread = Self.spread(warmest, coldest)
            // A cool start would lie far below the frog's hands, so the line gets lower then.
            let gap = ((warmest + coldest) / 2 + spread / 2 - (temperatures.prefix(8).max() ?? 0)) / spread
            let highest: CGFloat = isUnderWarning ? 40 : hasDayLine ? 50 : 60
            let height = min(max(26 / max(gap, 0.01), 36), highest)
            let top: CGFloat = isUnderWarning ? 46 : 72
            let labels = top + height + (isUnderWarning ? 52 : 54) * textScale
            return Levels(
                top: top, height: height, labels: labels, rain: labels + 20 * textScale,
                rainRoom: isUnderWarning ? 34 : 46)
        }
    }

    /// - Parameter levels: worked out from the temperatures shown.
    init(
        hours: [HourForecast], timeZone: TimeZone, now: Date, textScale: CGFloat, grid: Grid,
        figure: (HourForecast) -> String, levels: ([Double]) -> Levels
    ) {
        let marks = HourMark.marks(for: hours, timeZone: timeZone, now: now, figure: figure)
        let known = Dictionary(hours.map { ($0.date, $0) }, uniquingKeysWith: { first, _ in first })
        let start = marks.first?.date ?? now
        let end = Self.end(for: hours, now: now)
        let shown = marks.prefix { $0.date < end }.compactMap { mark in
            known[mark.date].map { (mark: mark, hour: $0) }
        }
        let starts = shown.indices.map { index in
            index == 0 || shown[index].hour.date.timeIntervalSince(shown[index - 1].hour.date) > Self.hourLength
        }

        let temperatures = shown.map(\.hour.temperature)
        let warmest = temperatures.max() ?? 0
        let coldest = temperatures.min() ?? 0
        let middle = (warmest + coldest) / 2
        let spread = Self.spread(warmest, coldest)
        let levels = levels(temperatures)
        (top, labels, rain, rainRoom) = (levels.top, levels.labels, levels.rain, levels.rainRoom)
        self.grid = grid
        // A drizzle must not look like a downpour only because nothing heavier follows.
        mostRain = max(1.8, shown.map(\.hour.precipitationAmount).max() ?? 0)

        let line = Self.calmed(temperatures, starts: starts)
        stops = shown.indices.map { index in
            let (mark, hour) = shown[index]
            return Stop(
                hour: hour, mark: mark,
                x: grid.lead + CGFloat(hour.date.timeIntervalSince(start) / Self.hourLength) * grid.column,
                y: levels.top + levels.height * (0.5 - (line[index] - middle) / spread), isStart: starts[index])
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var days: [Day] = []
        for (index, stop) in stops.enumerated() {
            let date = calendar.startOfDay(for: stop.hour.date)
            if let last = days.last, last.date == date {
                days[days.count - 1] = Day(date: date, stops: last.stops.lowerBound..<index + 1)
            } else {
                days.append(Day(date: date, stops: index..<index + 1))
            }
        }
        self.days = days
        startsNow = start <= now
        self.textScale = textScale
    }

    /// Fewer than eight degrees do not fill the height, or a calm day would look wild.
    private static func spread(_ warmest: Double, _ coldest: Double) -> Double { max(8, warmest - coldest) }

    /// Up to here the strip shows the hours, counted from the running one or, without it, from the next.
    static func end(for hours: [HourForecast], now: Date) -> Date {
        let start = hours.lazy.map(\.date).filter { $0.addingTimeInterval(hourLength) > now }.min() ?? now
        return start.addingTimeInterval(Double(count) * hourLength)
    }

    var width: CGFloat { (stops.last?.x ?? grid.lead) + grid.trailing }
    /// The height without rain in view, and with it.
    var dryHeight: CGFloat { labels + 18 * textScale }
    var wetHeight: CGFloat { rain + rainRoom + 36 * textScale }

    /// How far a rain column hangs down.
    func drop(_ amount: Double) -> CGFloat { max(8, amount / mostRain * rainRoom) }

    // MARK: Swiping

    /// - Parameters:
    ///   - column: how many hours the strip is swiped.
    ///   - isWet: whether an hour's rain or snow is shown.
    func look(at column: Int, isWet: (HourForecast) -> Bool) -> Look {
        guard let index = index(at: column) else { return Look() }
        return Look(
            day: days.first { $0.stops.contains(index) }?.date, hasRain: hasRain(after: index, isWet: isWet))
    }

    /// The hour the strip begins with once it is swiped, or `nil` at its beginning.
    func hour(at column: Int) -> Date? {
        column > 0 ? index(at: column).map { stops[$0].hour.date } : nil
    }

    /// How many hours the strip is swiped to begin with that one. 0 when it is over.
    func column(of hour: Date) -> Int {
        stops.first { $0.hour.date == hour }.map { Int((($0.x - grid.lead) / grid.column).rounded()) } ?? 0
    }

    private func index(at column: Int) -> Int? {
        let x = grid.lead + CGFloat(column) * grid.column
        // Within a gap, the next hour there is.
        return stops.firstIndex { $0.x > x - grid.column / 2 } ?? stops.indices.last
    }

    /// Whether only the running hour is wet. Its rain is then written beside it and opens no room below.
    func isWetOnlyNow(isWet: (HourForecast) -> Bool) -> Bool {
        guard let first = stops.first, isWet(first.hour) else { return false }
        return !hasRain(after: 0, isWet: isWet)
    }

    private func hasRain(after index: Int, isWet: (HourForecast) -> Bool) -> Bool {
        let end = stops[index].x + CGFloat(Self.hoursAhead) * grid.column
        return stops[(index + 1)...].contains { $0.x <= end && isWet($0.hour) }
    }

    /// How far the strip is swiped to show a day: from the hour before its first rain, else from its morning.
    func offset(showing date: Date, timeZone: TimeZone, isWet: (HourForecast) -> Bool) -> CGFloat {
        guard let day = days.first(where: { $0.date == date }), day.date != days.first?.date else { return 0 }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let first = day.stops.lowerBound
        let index = if let wet = day.stops.first(where: { isWet(stops[$0].hour) }) {
            max(first, wet - 1)
        } else {
            day.stops.first { calendar.component(.hour, from: stops[$0].hour.date) >= 6 } ?? first
        }
        return stops[index].x - grid.lead
    }

    // MARK: The line

    /// The calmest line that stays within half a degree of every hour. The numbers under it are rounded,
    /// so small steps between them would only make it tremble.
    static func calmed(_ temperatures: [Double], starts: [Bool]) -> [Double] {
        var line = temperatures
        let firsts = starts.indices.filter { starts[$0] }
        for (first, end) in zip(firsts, firsts.dropFirst() + [line.endIndex]) where end - first > 2 {
            let last = end - 1
            // After some fifty rounds nothing moves by a hundredth of a degree any more.
            for _ in 0..<60 {
                for index in (first + 1)...last {
                    func value(_ index: Int) -> Double { line[min(max(index, first), last)] }
                    let bend = value(index - 2) - 4 * value(index - 1) + 6 * value(index)
                        - 4 * value(index + 1) + value(index + 2)
                    // Beyond the end the last value goes on, so more of the sum is its own there.
                    let calmer = line[index] - 1.5 * bend / (index == last ? 3 : 6)
                    line[index] = min(max(calmer, temperatures[index] - 0.5), temperatures[index] + 0.5)
                }
            }
        }
        return line
    }

    /// The line through the hours. It never swings past one, and it breaks off where an hour is missing.
    var line: CGPath {
        let path = CGMutablePath()
        for piece in pieces { Self.draw(piece, column: grid.column, in: path, isStart: true) }
        return path
    }

    /// Everything between the line and the hour labels.
    var ground: CGPath { ground(to: labels) }

    func ground(to floor: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for piece in pieces {
            guard let first = piece.first, let last = piece.last else { continue }
            // The first hour stands on ground that reaches to the edge of the page.
            let left = first.x == grid.lead ? 0 : first.x
            path.move(to: CGPoint(x: left, y: floor))
            path.addLine(to: CGPoint(x: left, y: first.y))
            path.addLine(to: first)
            Self.draw(piece, column: grid.column, in: path, isStart: false)
            path.addLine(to: CGPoint(x: last.x, y: floor))
            path.closeSubpath()
        }
        return path
    }

    /// The hours that follow each other without a gap.
    private var pieces: [[CGPoint]] {
        stops.reduce(into: []) { pieces, stop in
            if stop.isStart || pieces.isEmpty { pieces.append([]) }
            pieces[pieces.count - 1].append(CGPoint(x: stop.x, y: stop.y))
        }
    }

    private static func draw(
        _ points: [CGPoint], column: CGFloat, in path: CGMutablePath, isStart: Bool
    ) {
        guard let first = points.first else { return }
        if isStart {
            path.move(to: first)
            // An hour alone is a dot.
            if points.count == 1 { path.addLine(to: first) }
        }
        let slopes = points.indices.map { index -> CGFloat in
            guard index > 0, index < points.count - 1 else { return 0 }
            let before = (points[index].y - points[index - 1].y) / column
            let after = (points[index + 1].y - points[index].y) / column
            // Flat on every hill and in every valley.
            return before * after > 0 ? 2 * before * after / (before + after) : 0
        }
        let third = column / 3
        for index in points.indices.dropFirst() {
            let (from, to) = (points[index - 1], points[index])
            path.addCurve(
                to: to, control1: CGPoint(x: from.x + third, y: from.y + slopes[index - 1] * third),
                control2: CGPoint(x: to.x - third, y: to.y - slopes[index] * third))
        }
    }
}

extension WeatherFormat {
    func showsRain(_ hour: HourForecast) -> Bool { showsRain(hour.precipitationAmount) }
}
