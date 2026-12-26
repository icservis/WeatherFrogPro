import CoreGraphics
import Foundation
import SwiftUI
import WeatherFrogKit

/// The lowest and the highest temperature of a day.
struct DayReach: Sendable, Hashable {
    let low: Double
    let high: Double

    /// `nil` when one of them is not a number.
    init?(_ day: DayForecast) {
        self.init(day.low, day.high)
    }

    init?(_ one: Double, _ other: Double) {
        guard one.isFinite, other.isFinite else { return nil }
        low = min(one, other)
        high = max(one, other)
    }
}

/// Where the temperatures of all days stand across the page. The words left and right of the river need
/// more room with larger text.
struct RiverScale: Sendable, Hashable {
    let reach: DayReach
    /// Text size over the usual one.
    var text: CGFloat = 1

    /// The least room the river itself keeps.
    static let leastWidth: CGFloat = 44
    /// A day without any difference is still a river.
    private static let leastReach: CGFloat = 12

    /// `nil` when no day has temperatures.
    init?(_ days: [DayReach], text: CGFloat = 1) {
        guard let low = days.map(\.low).min(), let high = days.map(\.high).max(),
              let reach = DayReach(low, high) else { return nil }
        self.reach = reach
        self.text = text
    }

    /// Kept free for the day, its symbol, its rain and its low, and for its high at the other side.
    var leading: CGFloat { 218 * text }
    var trailing: CGFloat { 58 * text }
    var row: CGFloat { 52 * text }

    var leastPageWidth: CGFloat { leading + Self.leastWidth + trailing }

    /// Where a temperature lies between the coldest and the warmest one, from 0 to 1.
    func share(_ celsius: Double) -> CGFloat {
        guard reach.high > reach.low else { return 0.5 }
        return min(1, max(0, (celsius - reach.low) / (reach.high - reach.low)))
    }

    /// Both banks of a day, on a page of this width.
    func banks(_ day: DayReach, width: CGFloat) -> ClosedRange<CGFloat> {
        let room = max(Self.leastReach, width - leading - trailing)
        let low = leading + room * share(day.low)
        let high = leading + room * share(day.high)
        guard high - low < Self.leastReach else { return low...high }
        let start = min(max((low + high - Self.leastReach) / 2, leading), leading + room - Self.leastReach)
        return start...(start + Self.leastReach)
    }

    /// The colours from the coldest to the warmest temperature.
    var colors: [Color] {
        (0...12).map { step in
            Color(TemperatureScale.color(celsius: reach.low + (reach.high - reach.low) * Double(step) / 12))
        }
    }
}

/// The river beside one day. Its bends to the days above and below end half way, where their own rows
/// go on, so that a row that grows only lengthens the straight piece in its middle.
struct RiverStretch: Sendable, Hashable {
    let scale: RiverScale
    let day: DayReach
    /// The neighbours, or `nil` where the river begins or ends.
    var above, below: DayReach?

    private static let corner: CGFloat = 14
    private static let end: CGFloat = 2

    func path(in size: CGSize) -> Path {
        let own = scale.banks(day, width: size.width)
        let bend = min(scale.row, size.height) / 2
        return Path { path in
            path.move(to: CGPoint(x: own.upperBound, y: bend))
            path.addLine(to: CGPoint(x: own.upperBound, y: size.height - bend))
            addEnd(
                to: &path, edge: size.height, from: own.upperBound, to: own.lowerBound,
                next: below.map { scale.banks($0, width: size.width) }.map { ($0.upperBound, $0.lowerBound) })
            path.addLine(to: CGPoint(x: own.lowerBound, y: bend))
            addEnd(
                to: &path, edge: 0, from: own.lowerBound, to: own.upperBound,
                next: above.map { scale.banks($0, width: size.width) }.map { ($0.lowerBound, $0.upperBound) })
            path.closeSubpath()
        }
    }

    /// From one bank round to the other, along the upper or the lower edge of the row.
    private func addEnd(
        to path: inout Path, edge: CGFloat, from start: CGFloat, to finish: CGFloat, next: (CGFloat, CGFloat)?
    ) {
        guard let current = path.currentPoint?.y else { return }
        guard let next else {
            let end = edge > current ? edge - Self.end : edge + Self.end
            let radius = min(Self.corner, abs(finish - start) / 2)
            path.addArc(
                tangent1End: CGPoint(x: start, y: end), tangent2End: CGPoint(x: finish, y: end), radius: radius)
            path.addArc(
                tangent1End: CGPoint(x: finish, y: end), tangent2End: CGPoint(x: finish, y: current), radius: radius)
            path.addLine(to: CGPoint(x: finish, y: current))
            return
        }
        // Half of the bend from the middle of this day to the middle of the next one.
        let step = (edge - current) / 4
        path.addCurve(
            to: CGPoint(x: (start + next.0) / 2, y: edge),
            control1: CGPoint(x: start, y: current + 2 * step),
            control2: CGPoint(x: (3 * start + next.0) / 4, y: edge - step))
        path.addLine(to: CGPoint(x: (finish + next.1) / 2, y: edge))
        path.addCurve(
            to: CGPoint(x: finish, y: current),
            control1: CGPoint(x: (3 * finish + next.1) / 4, y: edge - step),
            control2: CGPoint(x: finish, y: current + 2 * step))
    }
}

extension ForecastDay {
    var reach: DayReach? { forecast.flatMap(DayReach.init) }

    /// Every day from the first to the last with a forecast. One that is missing between them is there
    /// without a forecast, so that its neighbours are not taken for consecutive days.
    static func unbroken(_ days: [DayForecast], timeZone: TimeZone, now: Date) -> [ForecastDay] {
        let known = ForecastDay.days(from: days, hours: [], timeZone: timeZone, now: now)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return known.enumerated().flatMap { index, day in
            var run = [day]
            guard index + 1 < known.count else { return run }
            while let last = run.last, let next = calendar.date(byAdding: .day, value: 1, to: last.date),
                  calendar.startOfDay(for: next) < known[index + 1].date {
                run.append(ForecastDay(date: calendar.startOfDay(for: next), forecast: nil))
            }
            return run
        }
    }
}
