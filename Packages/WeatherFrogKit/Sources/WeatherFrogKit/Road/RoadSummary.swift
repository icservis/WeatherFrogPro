import Foundation

/// One short sentence about the whole drive. It says only what the stops say, each for the road halfway to the next.
public struct RoadSummary: Sendable, Hashable {
    struct Part: Sendable, Hashable {
        /// In the order of the road, each once.
        var kinds: [RoadHazard]
        let start: Date
        let startZone: TimeZone
        var end: Date
        var endZone: TimeZone

        fileprivate var worst: RoadHazard { kinds.max() ?? .dry }
        var length: TimeInterval { end.timeIntervalSince(start) }

        /// Goes on to the end of the next one, whatever lies between them.
        fileprivate mutating func join(_ next: Part) {
            kinds += next.kinds.filter { !kinds.contains($0) }
            end = next.end
            endZone = next.endZone
        }

        /// In whole seconds, or the smallest error of a sum would tell equal gaps apart.
        fileprivate func gap(to next: Part) -> TimeInterval { next.start.timeIntervalSince(end).rounded() }
    }

    /// So long has to be dry between two parts, or they are told as one. A little less than the usual part of a road,
    /// so that a dry stop between two wet ones is not called wet.
    private static let dryGap: TimeInterval = 40 * 60
    private static let mostParts = 2

    /// At most two, in the order of the road. None when it is dry from the start to the end.
    let parts: [Part]
    let leaving: Date
    let startZone: TimeZone

    /// `nil` when nothing bad is known but a stop has no weather. It cannot be called dry all the way then, and times
    /// of what is dry would sound as if it were wet outside of them.
    public init?(trip: RoadTrip, readings: [RoadReading]) {
        let hazards = Dictionary(readings.map { ($0.id, $0.hazard) }) { first, _ in first }
        guard let start = trip.stops.first else { return nil }
        leaving = trip.leaving
        startZone = start.timeZone

        func part(_ stop: RoadStop) -> Part? {
            guard let kind = hazards[stop.id], kind != .dry else { return nil }
            let stretch = trip.stretch(of: stop)
            return Part(
                kinds: [kind], start: trip.arrival(at: stretch.lowerBound), startZone: stop.timeZone,
                end: trip.arrival(at: stretch.upperBound), endZone: stop.timeZone)
        }
        // A stop without weather splits the road, so that no time runs across it.
        let pieces = trip.stops.split { hazards[$0.id] == nil }.map { $0.compactMap(part) }
        let told = Self.fewer(pieces.map(Self.joined))
        if told.isEmpty, trip.stops.contains(where: { hazards[$0.id] == nil }) { return nil }
        // Three kinds in one part are enough, and in two parts two each, or the sentence is no short one. One alone
        // would get the times of the whole part, and where rain turns to snow that rain would be called snow.
        let mostKinds = told.count == 1 ? 3 : 2
        parts = told
            .sorted { ($1.worst, $1.length, $0.start) < ($0.worst, $0.length, $1.start) }
            .prefix(Self.mostParts)
            .sorted { $0.start < $1.start }
            .map { Self.shortened($0, to: mostKinds) }
    }

    /// Those with hardly any dry road between them are one.
    private static func joined(_ parts: [Part]) -> [Part] {
        parts.reduce(into: []) { joined, next in
            if let last = joined.last, last.gap(to: next) < dryGap {
                joined[joined.count - 1].join(next)
            } else {
                joined.append(next)
            }
        }
    }

    /// Neighbours with the least dry road between them become one until few enough are left. To drop one instead would
    /// let a person drive into weather of which the sentence said nothing.
    /// - Parameter pieces: the parts between the stops without weather, across which none become one.
    private static func fewer(_ pieces: [[Part]]) -> [Part] {
        var pieces = pieces
        while pieces.joined().count > mostParts {
            let gaps = pieces.indices.flatMap { piece in
                zip(pieces[piece], pieces[piece].dropFirst()).enumerated().map { index, pair in
                    (piece: piece, index: index, length: pair.0.gap(to: pair.1))
                }
            }
            guard let least = gaps.min(by: { $0.length < $1.length }) else { break }
            let next = pieces[least.piece].remove(at: least.index + 1)
            pieces[least.piece][least.index].join(next)
        }
        return Array(pieces.joined())
    }

    /// Only the worst are named, in the order of the road.
    private static func shortened(_ part: Part, to mostKinds: Int) -> Part {
        var part = part
        let worst = part.kinds.sorted(by: >).prefix(mostKinds)
        part.kinds = part.kinds.filter(worst.contains)
        return part
    }
}
