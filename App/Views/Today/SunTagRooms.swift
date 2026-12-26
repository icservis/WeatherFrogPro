import CoreGraphics
import Foundation

/// Where the times of sunrise and sunset have room: under the ground, between the ends of the arc over it.
/// On a short day there is little, but more beside the arc.
struct SunTagRooms: Sendable, Hashable {
    let isBeside: Bool
    let sunrise, sunset: ClosedRange<CGFloat>

    private static let margin: CGFloat = 20
    /// Between the foot of a time beside the arc and the ground.
    static let air: CGFloat = 8

    /// - Parameters:
    ///   - now: a sun in the sky keeps the names away from it.
    ///   - time: the size of a written time.
    init(arc: SunArc, width: CGFloat, sunrise: Date?, sunset: Date?, now: Date, time: CGSize) {
        let rise = sunrise.map { arc.share(of: $0) * width } ?? 0
        let set = sunset.map { arc.share(of: $0) * width } ?? width
        let end = width - Self.margin

        // The sun at the ground is wider than the line. Asked for at any time of the day, or the times would
        // move when it rises.
        let sun: CGFloat = 19
        let isShort = if let sunrise, let sunset { sunset.timeIntervalSince(sunrise) < 12 * 3600 } else { false }
        let beside = min(rise - sun - Self.margin, end - set - sun)
        isBeside = isShort && (beside >= time.width || beside >= (set - rise) / 2 - 8)

        if isBeside {
            // The names stand over the times, where the arc is narrower.
            let names = arc.horizon - Self.air - time.height
            let line = arc.span(over: names) ?? 0.5...0.5
            var left = line.lowerBound * width - 6
            var right = line.upperBound * width + 6
            let place = arc.share(of: now)
            let height = arc.height(at: place)
            if height < arc.horizon, height > names - 2 * time.height {
                if place < 0.5 {
                    left = min(left, place * width - sun)
                } else {
                    right = max(right, place * width + sun)
                }
            }
            self.sunrise = Self.margin...max(Self.margin, left)
            self.sunset = min(end, right)...end
        } else {
            let start = max(Self.margin, rise + 4)
            let end = max(start, min(end, set - 4))
            let middle = (start + end) / 2
            let gap = min(4, middle - start)
            self.sunrise = start...middle - gap
            self.sunset = middle + gap...end
        }
    }
}
