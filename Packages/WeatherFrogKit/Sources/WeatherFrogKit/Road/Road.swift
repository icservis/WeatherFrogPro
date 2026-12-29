import Foundation

public struct RoadPoint: Sendable, Hashable {
    public let latitude: Double
    public let longitude: Double
    /// How much of the road lies behind this point, from 0 to 1, by the distance on the ground.
    public let share: Double
}

/// A road as a map service found it.
///
/// It belongs to that service and may be kept in memory only. So nothing in this folder is `Codable`.
public struct Road: Sendable, Hashable {
    /// From the start to the end, their shares never falling.
    public let points: [RoadPoint]
    /// In metres.
    public let length: Double
    /// In seconds.
    public let duration: TimeInterval

    /// `nil` for a track that leads nowhere or holds a number that is none.
    public init?(track: [(latitude: Double, longitude: Double)], length: Double, duration: TimeInterval) {
        guard track.count > 1, length.isFinite, length > 0, duration.isFinite, duration > 0,
              track.allSatisfy({ (-90...90).contains($0.latitude) && $0.longitude.isFinite })
        else { return nil }
        // The sum is our own, as the length of the service need not agree with its points.
        var way = 0.0
        var ways = [way]
        for (from, to) in zip(track, track.dropFirst()) {
            way += TownList.distance(from.latitude, from.longitude, to.latitude, to.longitude)
            ways.append(way)
        }
        guard way > 0 else { return nil }
        points = zip(track, ways).map {
            RoadPoint(latitude: $0.latitude, longitude: Self.withinTheDateLine($0.longitude), share: $1 / way)
        }
        self.length = length
        self.duration = duration
    }

    /// The place after such a share of the road, also between two points.
    public func point(at share: Double) -> RoadPoint {
        guard share > 0 else { return points[0] }
        guard share < 1 else { return points[points.count - 1] }
        // The first point that is not before the share. A road has thousands of them, so the search halves.
        var (low, high) = (1, points.count - 1)
        while low < high {
            let middle = (low + high) / 2
            if points[middle].share < share { low = middle + 1 } else { high = middle }
        }
        let (from, to) = (points[low - 1], points[low])
        let part = (share - from.share) / (to.share - from.share)
        // The shorter way round, or a step over the date line would lead around the Earth.
        let east = (to.longitude - from.longitude).remainder(dividingBy: 360)
        return RoadPoint(
            latitude: from.latitude + (to.latitude - from.latitude) * part,
            longitude: Self.withinTheDateLine(from.longitude + east * part), share: share)
    }

    private static func withinTheDateLine(_ longitude: Double) -> Double {
        (-180...180).contains(longitude) ? longitude : longitude.remainder(dividingBy: 360)
    }
}
