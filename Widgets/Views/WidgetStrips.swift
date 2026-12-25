import SwiftUI
import WeatherFrogKit

/// The next hours: a line in the colours of its warmth, a symbol where the sky changes, a figure and an hour
/// under every second hour.
struct HoursPlan: Sendable, Equatable {
    struct Stop: Sendable, Hashable {
        var share: Double
        var celsius: Double
    }

    var points: [CGPoint] = []
    var stops: [Stop] = []
    /// Top and foot of the light under the line.
    var top: CGFloat = 0
    var base: CGFloat = 0
    var lines: [WidgetPlan.Line] = []
    var symbols: [WidgetPlan.Symbol] = []

    /// Room for the hours, and what is wet needs more.
    static func height(isWet: Bool, scale: CGFloat) -> CGFloat {
        (isWet ? 96 : 86) + (scale - 1) * (isWet ? 64 : 51)
    }

    /// The least height at the drawn size in which no figure runs into the hour under it.
    static func least(isWet: Bool) -> CGFloat { isWet ? 77 : 65 }

    /// Of everything but the line itself, at the drawn size.
    private static func words(isWet: Bool) -> CGFloat { 49 + (isWet ? 26 : 14) }

    /// - Parameter scale: the wish. The strip takes what its height allows.
    init(_ all: WidgetHours, frame: CGRect, columns: Int, scale wish: CGFloat, now: String) {
        // The largest letters whose columns still stand apart.
        var scale = max(1, min(wish, (frame.height - 6) / Self.words(isWet: all.isWet)))
        // Counted with the missing ones, so that a gap does not cost the hours at the end.
        var count = columns
        while !Self.fits(all.prefix(count), in: frame, scale: scale, now: now) {
            if scale > 1 { scale = max(1, scale - 0.04) } else if count > 2 { count -= 1 } else { break }
        }
        let hours = all.prefix(count)
        let last = Self.last(hours)
        // Hours after the last column would run out of the strip.
        let shown = hours.points.filter { $0.offset <= last }
        func x(_ offset: Int) -> CGFloat { Self.x(offset, hours, in: frame, scale: scale) }

        base = frame.maxY - (hours.isWet ? 26 : 14) * scale
        top = frame.minY + 24 * scale
        let span = max(6, base - 20 * scale - top - 5)
        let warmth = shown.map(\.temperature)
        let high = warmth.max() ?? 0, low = warmth.min() ?? 0
        // A calm day must not look like a wild one.
        let reach = max(6, high - low)
        let raw = shown.map { point in
            top + span * (0.5 - (point.temperature - (high + low) / 2) / reach)
        }
        points = shown.enumerated().map { index, point in
            let isEnd = index == 0 || index == raw.count - 1
            let y = isEnd ? raw[index] : (raw[index - 1] + 2 * raw[index] + raw[index + 1]) / 4
            return CGPoint(x: x(point.offset), y: y)
        }
        stops = shown.map { Stop(share: Double($0.offset) / Double(last), celsius: $0.temperature) }

        let types = Self.types(scale)
        for column in hours.columns {
            let at = x(column.offset)
            guard let y = Self.height(of: points, at: at) else { continue }
            if column.showsSymbol {
                symbols.append(WidgetPlan.Symbol(
                    name: column.symbolName, size: 21 * 0.8 * scale, middle: CGPoint(x: at, y: y - 16.5 * scale)))
            }
            if column.showsFigure {
                lines.append(WidgetPlan.Line(
                    text: column.figure, type: types.figure, ink: .ink, x: at + 2, y: y + 6, side: .center))
            }
            lines.append(WidgetPlan.Line(
                text: column.isNow ? now : column.label, type: Self.hourType(column, scale),
                ink: column.isNow ? .ink : .ink2, x: at, y: base, side: .center))
            if let chance = column.chance {
                lines.append(WidgetPlan.Line(
                    text: chance, type: types.chance, ink: .blue, x: at, y: base + 13 * scale, side: .center))
            }
        }
    }

    private static func types(_ scale: CGFloat) -> (figure: WidgetType, chance: WidgetType) {
        (WidgetType(size: 15, line: 17, weight: .semibold, tracking: -0.02).scaled(scale),
         WidgetType(size: 11, line: 13, weight: .semibold, tracking: 0).scaled(scale))
    }

    private static func hourType(_ column: WidgetHours.Column, _ scale: CGFloat) -> WidgetType {
        WidgetType(size: 11, line: 13, weight: column.isNow ? .semibold : .medium, tracking: 0).scaled(scale)
    }

    private static func inset(_ hours: WidgetHours, scale: CGFloat) -> CGFloat {
        (hours.hasLongFigures ? 21 : 17) * scale
    }

    /// The hour at the right end. Seen as a whole, so that dropping a column does not squeeze the rest.
    private static func last(_ hours: WidgetHours) -> Int { max(1, hours.columns.last?.offset ?? 1) }

    private static func x(_ offset: Int, _ hours: WidgetHours, in frame: CGRect, scale: CGFloat) -> CGFloat {
        let inset = inset(hours, scale: scale)
        return frame.minX + inset + (frame.width - 2 * inset) * CGFloat(offset) / CGFloat(last(hours))
    }

    /// Of the line at a place where there may be no hour, only one before and one after it.
    private static func height(of points: [CGPoint], at x: CGFloat) -> CGFloat? {
        guard let after = points.first(where: { $0.x >= x - 0.01 }) else { return points.last?.y }
        guard let before = points.last(where: { $0.x < x - 0.01 }), after.x > x + 0.01 else { return after.y }
        return before.y + (after.y - before.y) * (x - before.x) / (after.x - before.x)
    }

    private static func fits(_ hours: WidgetHours, in frame: CGRect, scale: CGFloat, now: String) -> Bool {
        guard hours.columns.count > 1 else { return true }
        let types = types(scale)
        // Where the columns really stand: beside a missing hour they are closer than the rest.
        let places = hours.columns.map { x($0.offset, hours, in: frame, scale: scale) }
        func fits(_ widths: [CGFloat?], gap: CGFloat) -> Bool {
            zip(zip(widths, widths.dropFirst()), zip(places, places.dropFirst())).allSatisfy { widths, places in
                guard let left = widths.0, let right = widths.1 else { return true }
                return (left + right) / 2 + gap <= places.1 - places.0
            }
        }
        return fits(hours.columns.map { hourType($0, scale).width(of: $0.isNow ? now : $0.label) }, gap: 4)
            && fits(hours.columns.map { $0.chance.map(types.chance.width) }, gap: 4)
            && fits(hours.columns.map { $0.showsFigure ? types.figure.width(of: $0.figure) : nil }, gap: 2)
    }
}

/// The next days as a river of warmth: its left bank is the low, its right bank the high.
struct DaysPlan: Sendable, Equatable {
    struct Bank: Sendable, Hashable {
        var y, low, high: CGFloat
    }

    var banks: [Bank] = []
    var top: CGFloat = 0
    var foot: CGFloat = 0
    /// From the coldest to the warmest place.
    var left: CGFloat = 0
    var right: CGFloat = 0
    var coldest = 0.0
    var warmest = 0.0
    var lines: [WidgetPlan.Line] = []
    var symbols: [WidgetPlan.Symbol] = []

    /// The least height of a row at the drawn size, and the height it likes.
    static let leastRow: CGFloat = 23
    static let row: CGFloat = 27

    init?(_ days: [WidgetWeather.Day], y: CGFloat, width: CGFloat, row: CGFloat, scale: CGFloat) {
        guard let coldest = days.map(\.low).min(), let warmest = days.map(\.high).max() else { return nil }
        self.coldest = coldest
        self.warmest = warmest
        let type = WidgetType(size: 15, line: 20, weight: .semibold).scaled(scale)
        let small = WidgetType(size: 13, line: 18, weight: .semibold, tracking: 0).scaled(scale)
        var low = type
        low.weight = .medium

        // Weekday, symbol and chance stand in columns, wide enough for the widest of them.
        let names = days.map { type.width(of: $0.name) }.max() ?? 0
        let symbol = max(58, 16 + names + 8)
        let chance = symbol + 30 * scale
        let chances = days.compactMap(\.chance).map(small.width).max() ?? 0
        let lows = days.map { low.width(of: $0.lowText) }.max() ?? 0
        let highs = days.map { type.width(of: $0.highText) }.max() ?? 0
        let isWide = days.contains { $0.lowText.count > 3 || $0.highText.count > 3 }
        left = max(width * 0.575 + (isWide ? 4 : 0), chance + chances + lows + 12)
        right = min(width - (isWide ? 58 : 50), width - highs - 15)
        let left = left, reach = max(20, right - left)
        func x(_ celsius: Double) -> CGFloat {
            left + reach * (celsius - coldest) / max(1, warmest - coldest)
        }

        top = y + 2
        foot = y + row * CGFloat(days.count) - 2
        for (index, day) in days.enumerated() {
            let middle = y + row * (CGFloat(index) + 0.5)
            let bank = Bank(y: middle, low: x(day.low), high: x(day.high))
            banks.append(bank)
            let upper = middle - type.line / 2
            lines.append(WidgetPlan.Line(text: day.name, type: type, ink: .ink, x: 16, y: upper))
            symbols.append(WidgetPlan.Symbol(
                name: day.symbolName, size: 21 * 0.8 * scale, middle: CGPoint(x: symbol + 10.5 * scale, y: middle)))
            if let text = day.chance {
                lines.append(WidgetPlan.Line(
                    text: text, type: small, ink: .blue, x: chance, y: middle - small.line / 2))
            }
            lines.append(WidgetPlan.Line(
                text: day.lowText, type: low, ink: .ink2, x: bank.low - 6, y: upper, side: .trailing))
            lines.append(WidgetPlan.Line(text: day.highText, type: type, ink: .ink, x: bank.high + 7, y: upper))
        }
    }
}
