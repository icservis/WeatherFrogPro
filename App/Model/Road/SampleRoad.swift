#if DEBUG
import CoreLocation
import WeatherFrogKit

/// A made-up road between two places: a line with soft bends by arithmetic, and other weather along its way.
/// Nothing of it comes from a map service.
struct SampleRoad: Sendable {
    let road: Road
    private let ends: [Coordinate]

    /// In metres per second, about 90 km/h.
    private static let speed = 25.0
    /// Metres between two points.
    private static let step = 1000.0
    private static let mostPoints = 3000
    /// In the order of the road. The words are those of `SkyHand`.
    private static let weathers = [
        "word:fog,degrees:3", "word:snow,degrees:-2", "word:rain,degrees:5", "word:partlyCloudy,degrees:9",
        "word:clear,degrees:12",
    ]

    /// `nil` when both are the same place.
    init?(from start: Coordinate, to end: Coordinate) {
        let count = min(Self.mostPoints, max(50, Int(Self.distance(start, end) / Self.step)))
        let north = end.latitude - start.latitude
        let east = (end.longitude - start.longitude).remainder(dividingBy: 360)
        // A degree to the east is shorter than one to the north, and near a pole it is next to nothing.
        let shrink = max(0.2, cos((start.latitude + end.latitude) / 2 * .pi / 180))
        let track = (0...count).map { index in
            let part = Double(index) / Double(count)
            // Both are nothing at the ends.
            let side = 0.06 * sin(part * 2 * .pi) + 0.015 * sin(part * 5 * .pi)
            return (
                latitude: min(89, max(-89, start.latitude + north * part + side * east * shrink)),
                longitude: start.longitude + east * part - side * north / shrink)
        }
        let length = zip(track, track.dropFirst()).reduce(0) { sum, pair in
            sum + CLLocation(latitude: pair.0.latitude, longitude: pair.0.longitude)
                .distance(from: CLLocation(latitude: pair.1.latitude, longitude: pair.1.longitude))
        }
        guard let road = Road(track: track, length: length, duration: length / Self.speed) else { return nil }
        self.road = road
        ends = [start, end]
    }

    /// The weather for a place on the way, or `nil` for one that is not on it. The ends keep that of their own page.
    func weather(at place: Coordinate) -> SkyHand? {
        guard !ends.contains(place),
              let nearest = road.points.min(by: { Self.distance($0, place) < Self.distance($1, place) }),
              Self.distance(nearest, place) < max(1.5 * Self.step, road.length / Double(road.points.count))
        else { return nil }
        let count = Self.weathers.count
        let index = Int((nearest.share * Double(count)).rounded()) - 1
        return SkyHand(Self.weathers[min(count - 1, max(0, index))])
    }

    private static func distance(_ from: Coordinate, _ to: Coordinate) -> Double {
        CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
    }

    private static func distance(_ from: RoadPoint, _ to: Coordinate) -> Double {
        CLLocation(latitude: from.latitude, longitude: from.longitude)
            .distance(from: CLLocation(latitude: to.latitude, longitude: to.longitude))
    }
}
#endif
