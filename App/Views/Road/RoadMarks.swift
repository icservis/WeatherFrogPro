import CoreGraphics
import WeatherFrogKit

/// Where the stops of a drive and their signs are on the screen, whoever draws the map under them. Points are counted
/// from the left in every language.
struct RoadMarks: Sendable, Equatable {
    /// All that decides on it.
    struct Question: Sendable, Equatable {
        let drive: RoadDrive
        let fit: RoadFit
        /// Measured, since times and degrees differ in length.
        let signs: [RoadStop.ID: CGSize]
        let stage: RoadStage
        let rest: RoadStage.Rest
        let isMirrored: Bool
    }

    /// Of every stop.
    private(set) var spots: [RoadStop.ID: CGPoint] = [:]
    /// Of the signs that have room.
    private(set) var signs: [RoadStop.ID: CGRect] = [:]

    init() {}

    init(_ question: Question, trace: RoadTrace) {
        let (drive, fit) = (question.drive, question.fit)
        for stop in drive.stops { spots[stop.id] = fit.point(of: drive.trip.road.point(at: stop.stop.share)) }
        signs = RoadSigns.places(
            of: drive.stops.compactMap { stop in
                guard let spot = spots[stop.id], let sign = question.signs[stop.id] else { return nil }
                return RoadSigns.Spot(id: stop.id, point: spot, sign: sign)
            },
            read: drive.read, road: trace.points.map(fit.point),
            in: question.stage.signRoom(question.rest, isMirrored: question.isMirrored),
            isSmall: question.stage.hasSmallSigns(question.rest))
    }

    /// A stop with its sign, as one frame that holds both.
    func frame(of stop: RoadStop.ID) -> CGRect? {
        guard let spot = spots[stop], let sign = signs[stop] else { return nil }
        return sign.union(CGRect(origin: spot, size: .zero))
    }

    /// The stop whose sign or dot a finger means: the nearest one, with 44 for each to be hit in.
    func stop(at finger: CGPoint) -> RoadStop.ID? {
        var nearest: (stop: RoadStop.ID, distance: CGFloat)?
        // In their order, so that the same finger always means the same.
        for stop in spots.keys.sorted() {
            guard let spot = spots[stop] else { continue }
            let dot = hypot(finger.x - spot.x, finger.y - spot.y)
            var distance = dot <= Self.reach ? dot : .infinity
            if let sign = signs[stop] {
                let across = max(sign.minX - finger.x, 0, finger.x - sign.maxX)
                let down = max(sign.minY - finger.y, 0, finger.y - sign.maxY)
                if across == 0, down <= max(0, Self.reach - sign.height / 2) { distance = min(distance, down) }
            }
            if distance < nearest?.distance ?? .infinity { nearest = (stop, distance) }
        }
        return nearest?.stop
    }

    static let reach: CGFloat = 22
}
