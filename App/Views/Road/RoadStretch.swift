import WeatherFrogKit

/// A piece of the road in one colour. The colour changes halfway between two stops.
struct RoadStretch: Sendable, Hashable {
    var shares: ClosedRange<Double>
    /// `nil` as long as no weather is known there.
    let hazard: RoadHazard?

    /// The whole road, from the start to the end. Neighbours of one colour are one piece.
    static func all(of drive: RoadDrive) -> [RoadStretch] {
        drive.stops.reduce(into: []) { pieces, stop in
            let next = RoadStretch(shares: drive.trip.stretch(of: stop.stop), hazard: stop.reading?.hazard)
            // Two stops at one place have none between them.
            guard next.shares.lowerBound < next.shares.upperBound else { return }
            if let last = pieces.last, last.hazard == next.hazard {
                pieces[pieces.count - 1].shares = last.shares.lowerBound...next.shares.upperBound
            } else {
                pieces.append(next)
            }
        }
    }

    /// Its points, cut where the colour changes.
    func points(of road: Road) -> [RoadPoint] {
        [road.point(at: shares.lowerBound)]
            + road.points.filter { $0.share > shares.lowerBound && $0.share < shares.upperBound }
            + [road.point(at: shares.upperBound)]
    }
}
