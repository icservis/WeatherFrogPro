import CoreGraphics
import Foundation
import SwiftUI
import WeatherFrogKit

/// The temperature of one day from hour to hour, as a line that runs down the river.
struct DayCourse: Sendable, Hashable {
    struct Stop: Sendable, Hashable {
        /// Hours since the first one.
        let time: Double
        /// From 0 at the day's low to 1 at its high.
        let share: Double
    }

    /// Hours that follow each other. A missing hour ends one run and begins the next.
    let runs: [[Stop]]
    let start: Date
    /// Hours from the first to the last one.
    let length: Double

    /// Fewer hours make no line worth drawing.
    private static let leastHours = 3
    /// The line may leave the river by this much: hours go beyond the day's high and low now and then.
    private static let beyond = 0.04

    /// - Parameter hours: of one day, in order.
    init?(_ hours: [HourForecast], reach: DayReach) {
        let known = hours.filter(\.temperature.isFinite)
        guard known.count >= Self.leastHours, let first = known.first, let last = known.last else { return nil }
        start = first.date
        length = last.date.timeIntervalSince(first.date) / 3600
        var runs: [[HourForecast]] = []
        for hour in known {
            if let before = runs.last?.last, hour.date.timeIntervalSince(before.date) <= 3600 {
                runs[runs.count - 1].append(hour)
            } else {
                runs.append([hour])
            }
        }
        self.runs = runs.map { run in
            zip(run, Self.smoothed(run.map(\.temperature))).map { hour, celsius in
                let share = reach.high > reach.low ? (celsius - reach.low) / (reach.high - reach.low) : 0.5
                return Stop(
                    time: hour.date.timeIntervalSince(first.date) / 3600,
                    share: min(1 + Self.beyond, max(-Self.beyond, share)))
            }
        }
    }

    /// Whole degrees make steps. Each pass takes a quarter from both neighbours; the ends stay.
    private static func smoothed(_ values: [Double]) -> [Double] {
        var values = values
        for _ in 0..<4 {
            values = values.indices.map { index in
                guard index > 0, index < values.count - 1 else { return values[index] }
                return (values[index - 1] + 2 * values[index] + values[index + 1]) / 4
            }
        }
        return values
    }

    /// From bend to bend through the middles between the hours, so that it never swings past one.
    func path(between banks: ClosedRange<CGFloat>, hour: CGFloat) -> Path {
        let air = min(8, (banks.upperBound - banks.lowerBound) / 2)
        func point(_ stop: Stop) -> CGPoint {
            CGPoint(
                x: banks.lowerBound + air + (banks.upperBound - banks.lowerBound - 2 * air) * stop.share,
                y: stop.time * hour)
        }
        return path(through: point)
    }

    /// The same from left to right, for a river that lies on its side: warm is up.
    func path(acrossFrom start: CGFloat, hour: CGFloat, between banks: ClosedRange<CGFloat>) -> Path {
        let height = banks.upperBound - banks.lowerBound
        let air = min(7, 0.24 * height)
        return path(through: { stop in
            CGPoint(x: start + stop.time * hour, y: banks.upperBound - air - (height - 2 * air) * stop.share)
        })
    }

    private func path(through point: (Stop) -> CGPoint) -> Path {
        Path { path in
            for run in runs where run.count > 1 {
                let points = run.map(point)
                path.move(to: points[0])
                for (from, to) in zip(points.dropFirst(), points.dropFirst(2)) {
                    path.addQuadCurve(to: CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2), control: from)
                }
                path.addLine(to: points[points.count - 1])
            }
        }
    }

    /// The middles of the parts beside the line, in hours from its start: around 8, 14 and 21 o'clock, but
    /// never closer to each other than `gap`.
    func places(of parts: [DayPart.Name], day: Date, timeZone: TimeZone, gap: Double) -> [Double] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var places: [Double] = []
        for part in parts {
            let clock = switch part {
            case .morning: 8
            case .day: 14
            case .evening: 21
            }
            let date = calendar.date(bySettingHour: clock, minute: 0, second: 0, of: day) ?? start
            let place = min(max(date.timeIntervalSince(start) / 3600, 1), max(1, length))
            places.append(max(place, (places.last ?? -.infinity) + gap))
        }
        return places
    }
}
