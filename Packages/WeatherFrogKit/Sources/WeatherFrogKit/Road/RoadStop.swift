import Foundation

/// A place on a road whose weather is asked for.
public struct RoadStop: Sendable, Hashable, Identifiable {
    public enum Name: Sendable, Hashable {
        /// The ends are called what the person chose.
        case start, end
        case town(Town)
        case unnamed
    }

    /// Counted from the start.
    public let id: Int
    public let name: Name
    public let share: Double
    /// On the road, not in the middle of the town: a pass has other weather than the town below it.
    public let coordinate: Coordinate
    public let timeZone: TimeZone

    public init(id: Int, name: Name, share: Double, coordinate: Coordinate, timeZone: TimeZone) {
        self.id = id
        self.name = name
        self.share = share
        self.coordinate = coordinate
        self.timeZone = timeZone
    }
}

extension Road {
    private typealias TownOnTheWay = (town: Town, nearest: RoadPoint, score: Double)

    /// Below it only the ends are asked.
    private static let shortDrive: TimeInterval = 40 * 60
    private static let usualPart: TimeInterval = 55 * 60
    /// Each stop is a call of a monthly quota, so there are never more than twelve.
    private static let mostParts = 11
    /// How far a stop may move from its even place, as a share of a part. The windows touch, or a big town between
    /// two of them would have no stop.
    private static let window = 0.5
    /// So far apart two stops are at least, as a share of a part.
    private static let leastDistance = 1.0 / 3
    /// How far from the road a town may lie, in km.
    private static let townReach = 12.0
    /// How far the ends may lie from the town that they belong to, in km.
    private static let endReach = 20.0
    /// How far the town may lie that a lonely place is named after, in km. Further away the name would be misread as
    /// that of a place on the road.
    private static let nameReach = 30.0
    /// The same for its clock.
    private static let zoneReach = 150.0
    /// So many places of a window are compared with its towns: every 300 m on a usual drive.
    private static let samples = 300

    private var partCount: Int {
        guard duration >= Self.shortDrive else { return 1 }
        return Int(min(Double(Self.mostParts), max(2, (duration / Self.usualPart).rounded())))
    }

    /// The ends and about every hour a stop between them, at the towns along the way where there are any.
    /// - Parameter towns: without a list, or when it cannot be read, the stops stand evenly and have no names.
    public func stops(startZone: TimeZone, endZone: TimeZone, towns: TownList?) async -> [RoadStop] {
        let parts = partCount
        var stops: [RoadStop] = []
        func add(_ name: RoadStop.Name, _ point: RoadPoint, _ timeZone: TimeZone) {
            // A road holds only points that make a coordinate.
            guard let coordinate = Coordinate(latitude: point.latitude, longitude: point.longitude) else { return }
            stops.append(RoadStop(
                id: stops.count, name: name, share: point.share, coordinate: coordinate, timeZone: timeZone))
        }

        add(.start, points[0], startZone)
        var taken: Set<Int> = []
        if parts > 1 {
            for end in [points[0], points[points.count - 1]] {
                if let town = await town(nearest: end, in: towns, within: Self.endReach) { taken.insert(town.id) }
            }
        }
        // All towns on the road first, so that none is used up as the name of a lonely place long before it.
        let found = await townsOnTheWay(parts: parts, in: towns, besides: taken)
        taken.formUnion(found.values.map(\.town.id))
        for index in 1..<parts {
            let even = Double(index) / Double(parts)
            let nearerZone = even < 0.5 ? startZone : endZone
            if let best = found[index] {
                add(.town(best.town), best.nearest, best.town.timeZone ?? nearerZone)
                continue
            }
            let place = point(at: even)
            let near = await town(nearest: place, in: towns, within: Self.zoneReach)
            // Its clock is right also where its name is used up or would mislead.
            let name = near.flatMap { town in
                let away = TownList.distance(place.latitude, place.longitude, town.latitude, town.longitude)
                return away <= Self.nameReach && taken.insert(town.id).inserted ? RoadStop.Name.town(town) : nil
            }
            add(name ?? .unnamed, place, near?.timeZone ?? nearerZone)
        }
        add(.end, points[points.count - 1], endZone)
        return stops
    }

    /// The best town for each stop between the ends, by the number of the stop.
    private func townsOnTheWay(
        parts: Int, in towns: TownList?, besides ends: Set<Int>
    ) async -> [Int: TownOnTheWay] {
        guard let towns else { return [:] }
        var taken = ends
        func best(from first: Double, to last: Double) async -> TownOnTheWay? {
            guard first < last else { return nil }
            let piece = (0...Self.samples).map {
                point(at: (first + (last - first) * Double($0) / Double(Self.samples)) / Double(parts))
            }
            return try? await towns.biggestTown(along: piece, within: Self.townReach, besides: taken)
        }

        var wishes: [Int: TownOnTheWay] = [:]
        for index in 1..<parts {
            wishes[index] = await best(from: Double(index) - Self.window, to: Double(index) + Self.window)
        }
        // The biggest first. A smaller one that lies too near to it, or is the same, gives way to another.
        var found: [Int: TownOnTheWay] = [:]
        for (index, wish) in wishes.sorted(by: { ($1.value.score, $0.key) < ($0.value.score, $1.key) }) {
            var (first, last) = (Double(index) - Self.window, Double(index) + Self.window)
            if let before = found[index - 1] {
                first = max(first, before.nearest.share * Double(parts) + Self.leastDistance)
            }
            if let after = found[index + 1] {
                last = min(last, after.nearest.share * Double(parts) - Self.leastDistance)
            }
            let isFree = !taken.contains(wish.town.id)
                && (first...max(first, last)).contains(wish.nearest.share * Double(parts))
            found[index] = isFree ? wish : await best(from: first, to: last)
            if let town = found[index]?.town { taken.insert(town.id) }
        }
        return found
    }

    private func town(nearest point: RoadPoint, in towns: TownList?, within kilometers: Double) async -> Town? {
        try? await towns?.nearestTown(
            latitude: point.latitude, longitude: point.longitude, within: kilometers)
    }
}

extension Town {
    fileprivate var timeZone: TimeZone? { TimeZone(identifier: timeZoneIdentifier) }
}
