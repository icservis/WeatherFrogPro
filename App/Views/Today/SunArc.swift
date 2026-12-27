import CoreGraphics
import Foundation
import SwiftUI
import WeatherFrogKit

/// The sun's way over one day at one place, ready to be drawn. The day lies across the whole width.
struct SunArc: Sendable, Hashable {
    enum Kind: Sendable, Hashable { case rises, staysUp, staysDown }

    let kind: Kind
    let day: DateInterval
    private let place: Coordinate
    /// Of every quarter of an hour, down from the top.
    private let heights: [CGFloat]
    /// Where the sun rises and sets.
    let horizon: CGFloat

    private static let quarter: TimeInterval = 15 * 60
    /// The edges of the day and the sun's times disagree by less than this when the sun only just stays
    /// up or down, in degrees.
    private static let doubt = 1.0

    /// - Parameter daylight: from the forecast. It decides whether the sun rises, unless the sky says that
    ///   its times are only missing.
    init(day: DateInterval, place: Coordinate, daylight: Daylight?) {
        self.day = day
        self.place = place
        let degrees = stride(from: 0, through: day.duration, by: Self.quarter).map {
            SunHeight.degrees(at: day.start + $0, place: place)
        }
        let highest = degrees.max() ?? 0
        let lowest = degrees.min() ?? 0
        kind = switch daylight {
        case .polarNight where highest < SunHeight.horizon + Self.doubt: .staysDown
        case .polarDay where lowest > SunHeight.horizon - Self.doubt: .staysUp
        default: .rises
        }

        // Drawn is the sine of the height: it goes up and down as evenly as a wave, everywhere on earth.
        func sine(_ degrees: Double) -> Double { sin(degrees * .pi / 180) }
        let top: CGFloat = kind == .rises ? 22 : 90
        let depth: CGFloat = kind == .rises ? 180 : 120
        // At the poles the sun stands almost still, and the line has to be flat.
        let scale = depth / max(0.05, sine(highest) - sine(lowest))
        func y(_ degrees: Double) -> CGFloat { top + (sine(highest) - sine(degrees)) * scale }
        heights = degrees.map(y)
        horizon = switch kind {
        case .rises: y(SunHeight.horizon)
        // Under the words, and over the line.
        case .staysDown: min(max(y(SunHeight.horizon), 53), 80)
        case .staysUp: min(max(y(SunHeight.horizon), top + depth), top + depth + 24)
        }
    }

    /// The highest and the lowest point of the line.
    var peak: CGFloat { heights.min() ?? 0 }
    var foot: CGFloat { heights.max() ?? 0 }
    /// When the sun stands highest, as a share of the day.
    var noon: CGFloat {
        CGFloat(heights.firstIndex(of: peak) ?? 0) * Self.quarter / day.duration
    }

    /// How far into the day, from 0 to 1.
    func share(of date: Date) -> CGFloat {
        min(1, max(0, date.timeIntervalSince(day.start) / day.duration))
    }

    func height(at share: CGFloat) -> CGFloat {
        let place = share * day.duration / Self.quarter
        let index = min(Int(place), heights.count - 1)
        let next = min(index + 1, heights.count - 1)
        return heights[index] + (heights[next] - heights[index]) * (place - CGFloat(index))
    }

    /// How high the sun stands over the horizon, which gives its light the colour.
    func degrees(at share: CGFloat) -> Double {
        SunHeight.degrees(at: day.start + share * day.duration, place: place)
    }

    /// The part of the day in which the line runs over this height, or `nil` when it never does.
    func span(over y: CGFloat) -> ClosedRange<CGFloat>? {
        guard let first = heights.firstIndex(where: { $0 < y }), let last = heights.lastIndex(where: { $0 < y })
        else { return nil }
        /// Where the line crosses `y`, from the last quarter over it to the next one outside.
        func share(from inside: Int, to outside: Int) -> CGFloat {
            let way = heights.indices.contains(outside)
                ? (heights[inside] - y) / (heights[inside] - heights[outside]) * CGFloat(outside - inside) : 0
            return min(1, max(0, (CGFloat(inside) + way) * Self.quarter / day.duration))
        }
        return share(from: first, to: first - 1)...share(from: last, to: last + 1)
    }

    func line(width: CGFloat) -> Path {
        Path { path in
            path.addLines(heights.enumerated().map { index, y in
                CGPoint(x: Double(index) * Self.quarter / day.duration * width, y: y)
            })
        }
    }
}
