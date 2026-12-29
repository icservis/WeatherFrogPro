import CoreGraphics
import Foundation
import WeatherFrogKit

/// The road with only as many of its points as can be seen: a service sends thousands of them. No bend is off by more
/// than a point on the screen.
struct RoadTrace: Sendable, Hashable {
    let road: Road
    /// How closely the map is looked at. Every step is twice as close, so that a little zooming changes nothing.
    let level: Int
    let points: [RoadPoint]

    static func level(_ fit: RoadFit) -> Int { Int(log2(max(0.001, fit.scale)).rounded(.up)) }

    init(_ road: Road, level: Int) {
        (self.road, self.level) = (road, level)
        // Half a point at the closest this level is for. The pieces cut out of it may be off by that much more.
        points = Self.thinned(road.points, off: 0.5 / pow(2, Double(level)))
    }

    /// A piece of it, whose ends lie on the road itself.
    func points(in shares: ClosedRange<Double>) -> [RoadPoint] {
        [road.point(at: shares.lowerBound)]
            + points.filter { $0.share > shares.lowerBound && $0.share < shares.upperBound }
            + [road.point(at: shares.upperBound)]
    }

    /// Of every stretch it keeps the point that is furthest from the straight line between its ends, as long as that
    /// one is off by more than allowed (Douglas and Peucker).
    private static func thinned(_ points: [RoadPoint], off: Double) -> [RoadPoint] {
        guard points.count > 2 else { return points }
        let fit = RoadFit(
            latitude: points[0].latitude, longitude: points[0].longitude, at: .zero, scale: 1)
        let flat = points.map(fit.point)
        var isKept = [Bool](repeating: false, count: points.count)
        (isKept[0], isKept[points.count - 1]) = (true, true)
        var open = [(first: 0, last: points.count - 1)]
        while let (first, last) = open.popLast() {
            var (furthest, distance) = (first, off)
            for index in first..<last where index > first {
                let own = flat[index].distance(from: flat[first], to: flat[last])
                if own > distance { (furthest, distance) = (index, own) }
            }
            guard furthest > first else { continue }
            isKept[furthest] = true
            open.append((first, furthest))
            open.append((furthest, last))
        }
        return zip(points, isKept).filter(\.1).map(\.0)
    }
}

extension CGPoint {
    /// To the nearest place on a straight line that ends at both its ends.
    func distance(from start: CGPoint, to end: CGPoint) -> CGFloat {
        let (across, down) = (end.x - start.x, end.y - start.y)
        let length = across * across + down * down
        let part = length > 0 ? min(1, max(0, ((x - start.x) * across + (y - start.y) * down) / length)) : 0
        return hypot(x - start.x - across * part, y - start.y - down * part)
    }
}
