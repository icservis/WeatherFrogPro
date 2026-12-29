import CoreGraphics
import Foundation
import WeatherFrogKit

/// How the flat world lies on the screen, its north above and never turned: a road put into a frame as large as it
/// fits, a place put on a point, or what a map shows. MapKit draws the world as Mercator did, on a sphere.
struct RoadFit: Sendable, Hashable {
    /// Longitudes are counted from this one, the shorter way round, also over the date line.
    let start: Double
    /// Points on the screen for a degree of longitude.
    let scale: CGFloat
    /// Of the flat world, in its degrees, and the point on the screen where that lies.
    private let middle, center: CGPoint

    init(_ road: Road, in frame: CGRect) {
        self.init(road.points.map { ($0.latitude, $0.longitude) }, in: frame)
    }

    /// - Parameter largest: the scale that places close to each other do not go beyond.
    init(_ places: [(latitude: Double, longitude: Double)], in frame: CGRect, upTo largest: CGFloat = .infinity) {
        let start = places[0].longitude
        let flat = places.map { Self.flat($0.latitude, $0.longitude, start) }
        let across = flat.map(\.x), down = flat.map(\.y)
        let (left, right) = (across.min() ?? 0, across.max() ?? 0), (top, foot) = (down.min() ?? 0, down.max() ?? 0)
        self.start = start
        middle = CGPoint(x: (left + right) / 2, y: (top + foot) / 2)
        center = CGPoint(x: frame.midX, y: frame.midY)
        scale = min(
            largest, frame.width / max(right - left, 0.001), frame.height / max(foot - top, 0.001))
    }

    init(latitude: Double, longitude: Double, at point: CGPoint, scale: CGFloat) {
        (start, center, self.scale) = (longitude, point, scale)
        middle = Self.flat(latitude, longitude, longitude)
    }

    /// Of a map that shows such a part of the flat world in a frame, see `world(_:)`.
    init?(start: Double, world: CGRect, in frame: CGRect) {
        let scale = frame.width / world.width
        guard scale.isFinite, scale > 0, world.midX.isFinite, world.midY.isFinite else { return nil }
        (self.start, self.scale) = (start, scale)
        middle = CGPoint(x: (world.midX - start).remainder(dividingBy: 360), y: world.midY)
        center = CGPoint(x: frame.midX, y: frame.midY)
    }

    func point(of place: RoadPoint) -> CGPoint { point(latitude: place.latitude, longitude: place.longitude) }

    func point(latitude: Double, longitude: Double) -> CGPoint {
        let flat = Self.flat(latitude, longitude, start)
        return CGPoint(x: center.x + (flat.x - middle.x) * scale, y: center.y + (flat.y - middle.y) * scale)
    }

    /// What of the flat world lies in a frame on the screen, in degrees to the east of Greenwich and to the south of
    /// the equator.
    func world(_ frame: CGRect) -> CGRect {
        CGRect(
            x: start + middle.x + (frame.minX - center.x) / scale, y: middle.y + (frame.minY - center.y) / scale,
            width: frame.width / scale, height: frame.height / scale)
    }

    /// Where a point of the road lies in that world, without a leap at the date line.
    func world(of place: RoadPoint) -> CGPoint {
        let flat = Self.flat(place.latitude, place.longitude, start)
        return CGPoint(x: start + flat.x, y: flat.y)
    }

    /// Whether both show the same in a frame, but for a point.
    func isLike(_ other: RoadFit, in frame: CGRect) -> Bool {
        let (one, two) = (world(frame), other.world(frame))
        return start == other.start && [
            one.minX - two.minX, one.maxX - two.maxX, one.minY - two.minY, one.maxY - two.maxY,
        ].allSatisfy { abs($0) * scale < 1 }
    }

    private static func flat(_ latitude: Double, _ longitude: Double, _ start: Double) -> CGPoint {
        CGPoint(
            x: (longitude - start).remainder(dividingBy: 360),
            y: -log(tan(.pi / 4 + latitude * .pi / 360)) * 180 / .pi)
    }
}
