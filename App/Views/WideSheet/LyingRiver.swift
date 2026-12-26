import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// Where the ten days stand beside each other, while one of them may be open. All of it are numbers that can lie
/// between two states, so that words and river move together.
struct RiverColumns: Sendable, Hashable {
    /// Left ends, and widths with the room an open day has for its words.
    var lefts, widths: [CGFloat]
    /// Width of a day without that room.
    var column: CGFloat
    /// Upper and lower end of the river, and the height of the whole.
    var top, bottom, height: CGFloat

    /// - Parameters:
    ///   - open: the open day, and how wide it is.
    ///   - fold: what stays free for the fold, from the left end of the days.
    init(
        count: Int, column: CGFloat, open: (index: Int, width: CGFloat)? = nil, top: CGFloat, height: CGFloat,
        text: CGFloat = 1, fold: ClosedRange<CGFloat>? = nil
    ) {
        self.column = column
        self.top = top
        self.height = height
        bottom = height - 24 * text
        widths = (0..<count).map { $0 == open?.index ? open?.width ?? column : column }
        var x: CGFloat = 0
        lefts = widths.map { width in
            if let fold, x < fold.upperBound, x + column > fold.lowerBound { x = fold.upperBound }
            defer { x += width }
            return x
        }
    }

    var width: CGFloat { (lefts.last ?? 0) + (widths.last ?? 0) }
    /// Where the temperatures of a day stand.
    func middle(_ index: Int) -> CGFloat { lefts[index] + column / 2 }
}

/// The days as a river that lies on its side: the highs are its upper bank, the lows its lower one.
struct LyingRiver: Sendable, Hashable {
    /// `nil` where the forecast leaves a day out. The river stops there and begins again after it.
    let days: [DayReach?]
    let reach: DayReach

    static let end: CGFloat = 5
    private static let corner: CGFloat = 14

    init?(_ days: [DayReach?]) {
        let known = days.compactMap(\.self)
        guard let low = known.map(\.low).min(), let high = known.map(\.high).max(),
              let reach = DayReach(low, high) else { return nil }
        self.days = days
        self.reach = reach
    }

    /// Where a temperature stands, from 0 at the upper end to 1 at the lower one.
    func share(_ celsius: Double) -> CGFloat {
        guard reach.high > reach.low else { return 0.5 }
        return min(1, max(0, (reach.high - celsius) / (reach.high - reach.low)))
    }

    func y(_ celsius: Double, in columns: RiverColumns) -> CGFloat {
        columns.top + share(celsius) * (columns.bottom - columns.top)
    }

    /// Both banks of a day. One without any difference is still a river.
    func banks(_ day: DayReach, in columns: RiverColumns) -> ClosedRange<CGFloat> {
        let (high, low) = (y(day.high, in: columns), y(day.low, in: columns))
        guard low - high < 12 else { return high...low }
        let start = min(max((high + low) / 2 - 6, columns.top), max(columns.top, columns.bottom - 12))
        return start...(start + 12)
    }

    /// The colours from the warmest to the coldest temperature.
    var colors: [Color] {
        (0...12).map { step in
            Color(TemperatureScale.color(celsius: reach.high - (reach.high - reach.low) * Double(step) / 12))
        }
    }

    /// Where the present temperature lies in the first day.
    func now(_ celsius: Double, in columns: RiverColumns) -> CGPoint? {
        guard let today = days.first.flatMap(\.self) else { return nil }
        let banks = banks(today, in: columns)
        let air = min(9, (banks.upperBound - banks.lowerBound) / 2)
        return CGPoint(
            x: columns.middle(0),
            y: min(max(y(celsius, in: columns), banks.lowerBound + air), banks.upperBound - air))
    }

    func path(in columns: RiverColumns) -> Path {
        var path = Path()
        for run in runs { add(run, to: &path, in: columns) }
        return path
    }

    /// The days that follow each other.
    private var runs: [Range<Int>] {
        days.indices.reduce(into: []) { runs, index in
            guard days[index] != nil else { return }
            if let last = runs.last, last.upperBound == index {
                runs[runs.count - 1] = last.lowerBound..<index + 1
            } else {
                runs.append(index..<index + 1)
            }
        }
    }

    private func add(_ run: Range<Int>, to path: inout Path, in columns: RiverColumns) {
        // Straight below the words of a day, bent between two of them.
        let stops = run.compactMap { index in
            days[index].map { day in
                let left = columns.middle(index)
                let right = left + columns.widths[index] - columns.column
                return (left: left, right: right, banks: banks(day, in: columns))
            }
        }
        guard let first = stops.first, let last = stops.last else { return }
        let start = columns.lefts[run.lowerBound] + Self.end
        let end = columns.lefts[run.upperBound - 1] + columns.widths[run.upperBound - 1] - Self.end
        func corner(_ banks: ClosedRange<CGFloat>) -> CGFloat {
            min(Self.corner, (banks.upperBound - banks.lowerBound) / 2)
        }
        func bend(to x: CGFloat, _ y: CGFloat) {
            guard let from = path.currentPoint else { return }
            let middle = (from.x + x) / 2
            path.addCurve(
                to: CGPoint(x: x, y: y), control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: y))
        }

        let (left, right) = (corner(first.banks), corner(last.banks))
        path.move(to: CGPoint(x: start, y: first.banks.upperBound - left))
        path.addLine(to: CGPoint(x: start, y: first.banks.lowerBound + left))
        path.addQuadCurve(
            to: CGPoint(x: start + left, y: first.banks.lowerBound),
            control: CGPoint(x: start, y: first.banks.lowerBound))
        path.addLine(to: CGPoint(x: first.left, y: first.banks.lowerBound))
        for (index, stop) in stops.enumerated() {
            if index > 0 { bend(to: stop.left, stop.banks.lowerBound) }
            path.addLine(to: CGPoint(x: stop.right, y: stop.banks.lowerBound))
        }
        path.addLine(to: CGPoint(x: end - right, y: last.banks.lowerBound))
        path.addQuadCurve(
            to: CGPoint(x: end, y: last.banks.lowerBound + right), control: CGPoint(x: end, y: last.banks.lowerBound))
        path.addLine(to: CGPoint(x: end, y: last.banks.upperBound - right))
        path.addQuadCurve(
            to: CGPoint(x: end - right, y: last.banks.upperBound), control: CGPoint(x: end, y: last.banks.upperBound))
        path.addLine(to: CGPoint(x: last.right, y: last.banks.upperBound))
        for (index, stop) in stops.enumerated().reversed() {
            if index < stops.count - 1 { bend(to: stop.right, stop.banks.upperBound) }
            path.addLine(to: CGPoint(x: stop.left, y: stop.banks.upperBound))
        }
        path.addLine(to: CGPoint(x: start + left, y: first.banks.upperBound))
        path.addQuadCurve(
            to: CGPoint(x: start, y: first.banks.upperBound - left),
            control: CGPoint(x: start, y: first.banks.upperBound))
        path.closeSubpath()
    }

    /// The temperature of an open day through its hours, over the width it has.
    func course(_ course: DayCourse, day index: Int, midnight: Date, in columns: RiverColumns) -> Path {
        guard let day = days[index] else { return Path() }
        let banks = banks(day, in: columns)
        let width = columns.widths[index]
        let start = columns.lefts[index] + columns.column * 0.62
        let hour = (width - columns.column * 0.92) / 23
        let first = course.start.timeIntervalSince(midnight) / 3600
        return course.path(acrossFrom: start + first * hour, hour: hour, between: banks)
    }
}

/// Lets the columns move from one state to the next.
extension RiverColumns: Animatable {
    var animatableData: Numbers {
        get { Numbers(values: lefts + widths + [column, top, bottom, height]) }
        set {
            let count = lefts.count
            // Another number of days has nothing to move from.
            guard newValue.values.count == 2 * count + 4 else { return }
            lefts = Array(newValue.values[..<count])
            widths = Array(newValue.values[count..<2 * count])
            (column, top) = (newValue.values[2 * count], newValue.values[2 * count + 1])
            (bottom, height) = (newValue.values[2 * count + 2], newValue.values[2 * count + 3])
        }
    }

    struct Numbers: VectorArithmetic {
        var values: [CGFloat]

        static var zero: Numbers { Numbers(values: []) }

        static func + (left: Numbers, right: Numbers) -> Numbers { joined(left, right, +) }
        static func - (left: Numbers, right: Numbers) -> Numbers { joined(left, right, -) }

        /// `zero` has no numbers and stands for as many as the other has.
        private static func joined(
            _ left: Numbers, _ right: Numbers, _ sum: (CGFloat, CGFloat) -> CGFloat
        ) -> Numbers {
            let count = max(left.values.count, right.values.count)
            return Numbers(values: (0..<count).map { index in
                sum(
                    index < left.values.count ? left.values[index] : 0,
                    index < right.values.count ? right.values[index] : 0)
            })
        }

        mutating func scale(by factor: Double) { values = values.map { $0 * factor } }
        var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }
    }
}
