import CoreGraphics
import Testing
import WeatherFrogKit

struct RoadSignsTests {
    private let sign = CGSize(width: 100, height: 34)
    private let room = RoadSigns.Room(
        frame: CGRect(x: 8, y: 112, width: 386, height: 408), taken: [], isMirrored: false)

    private func spot(_ id: Int, _ x: CGFloat, _ y: CGFloat) -> RoadSigns.Spot<Int> {
        RoadSigns.Spot(id: id, point: CGPoint(x: x, y: y), sign: sign)
    }

    private func places(
        _ spots: [RoadSigns.Spot<Int>], read: Int? = nil, road: [CGPoint] = [], in room: RoadSigns.Room? = nil,
        isSmall: Bool = false
    ) -> [Int: CGRect] {
        RoadSigns.places(of: spots, read: read, road: road, in: room ?? self.room, isSmall: isSmall)
    }

    @Test func aSignStandsBesideItsStop() {
        #expect(places([spot(0, 200, 300)])[0] == CGRect(x: 222, y: 283, width: 100, height: 34))
        #expect(places([spot(0, 200, 300)], isSmall: true)[0]?.minX == 220)
        // On the other side where the window ends.
        #expect(places([spot(0, 300, 300)])[0]?.maxX == 278)
        let mirrored = RoadSigns.Room(frame: room.frame, taken: [], isMirrored: true)
        #expect(places([spot(0, 200, 300)], in: mirrored)[0]?.maxX == 178)
    }

    @Test func theReadStopGetsItsRoomFirstAndThenTheEnds() {
        // All in one place.
        let crowd = (0..<6).map { spot($0, 200, 300) }
        let read = places(crowd, read: 3)
        // Nearer by the line around it.
        #expect(read[3]?.minX == 219.5 && read[3]?.midY == 300)
        #expect(read[0]?.maxX == 178)
        let unread = places(crowd)
        #expect(unread[0]?.minX == 222 && unread[5]?.maxX == 178)
    }

    @Test func noSignLiesOnTheRoadEvenBetweenTwoOfItsPoints() throws {
        // The road goes to the right, so the sign cannot stand there.
        let road = [CGPoint(x: 200, y: 300), CGPoint(x: 390, y: 300)]
        let place = try #require(places([spot(0, 200, 300)], road: road)[0])
        #expect(place.maxX == 178)
        // Across, a road that runs through the whole room leaves only what is above or below.
        let across = [CGPoint(x: 0, y: 300), CGPoint(x: 402, y: 300)]
        let above = try #require(places([spot(0, 200, 300)], road: across)[0])
        #expect(above.maxY < 300 - RoadSigns.halfRoad || above.minY > 300 + RoadSigns.halfRoad)
    }

    @Test func nothingIsCoveredAndNothingLeavesTheRoom() {
        let head = CGRect(x: 88, y: 62, width: 226, height: 44), frog = CGRect(x: 192, y: 496, width: 160, height: 60)
        let room = RoadSigns.Room(frame: room.frame, taken: [head, frog], isMirrored: false)
        let all = places([spot(0, 200, 114), spot(1, 200, 505)], in: room)
        for place in all.values { #expect(room.frame.contains(place) && !place.intersects(frog)) }
        #expect(places([spot(0, 200, 700)], in: room).isEmpty)
    }

    @Test(arguments: RoadSamples.Length.allCases, [false, true])
    func theSignsOfADriveKeepToTheRule(_ length: RoadSamples.Length, _ isMirrored: Bool) throws {
        let stage = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)
        let drive = try #require(RoadSamples.drive(length))
        for rest in [RoadStage.Rest.low, .up] {
            let fit = RoadFit(drive.trip.road, in: stage.road(rest)), isSmall = stage.hasSmallSigns(rest)
            let road = drive.trip.road.points.map(fit.point)
            let room = stage.signRoom(rest, isMirrored: isMirrored)
            let places = RoadSigns.places(
                of: drive.stops.map { stop in
                    RoadSigns.Spot(
                        id: stop.id, point: fit.point(of: drive.trip.road.point(at: stop.stop.share)),
                        sign: isSmall ? CGSize(width: 58, height: 28) : CGSize(width: 108, height: 34))
                },
                read: drive.read, road: road, in: room, isSmall: isSmall)
            #expect(places[drive.read] != nil && places.count >= min(6, drive.stops.count))
            for (id, place) in places {
                #expect(room.frame.contains(place) && !room.taken.contains { $0.intersects(place) })
                #expect(!zip(road, road.dropFirst()).contains { place.isCrossed(from: $0, to: $1) })
                for (other, its) in places where other != id {
                    #expect(!its.insetBy(dx: -2.9, dy: -2.9).intersects(place))
                }
            }
        }
    }

    // MARK: Roads to the west and round about

    /// Towns by longitude and latitude, joined by a road with small bends.
    enum Way: CaseIterable {
        case west, ring, east

        var towns: [(Double, Double)] {
            switch self {
            case .west:
                [(16.37, 48.21), (15.63, 48.2), (14.29, 48.31), (13.04, 47.8), (11.58, 48.14), (10.9, 48.37)]
            case .ring:
                [(14.42, 50.09), (14.66, 49.41), (14.47, 48.97), (15.59, 49.4), (16.61, 49.2), (15.83, 50.21),
                 (14.1, 50.14)]
            case .east: [(12.4, 49), (13.4, 49), (14.4, 49), (15.4, 49), (16.4, 49)]
            }
        }

        var road: [(latitude: Double, longitude: Double)] {
            zip(towns, towns.dropFirst()).flatMap { from, to in
                (0..<40).map { step in
                    let part = Double(step) / 40, bend = 0.07 * sin(.pi * part) + 0.028 * sin(3 * .pi * part)
                    let (north, east) = (to.1 - from.1, to.0 - from.0)
                    return (from.1 + north * part - east * bend * 0.6, from.0 + east * part + north * bend * 1.6)
                }
            } + [(towns[towns.count - 1].1, towns[towns.count - 1].0)]
        }
    }

    @Test(arguments: Way.allCases, [RoadStage.Rest.low, .up])
    func theReadStopAlwaysHasASignAndEachStandsAtItsOwn(_ way: Way, _ rest: RoadStage.Rest) throws {
        let road = try #require(Road(track: way.road, length: 700_000, duration: 24_000))
        let stage = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)
        let fit = RoadFit(road, in: stage.road(rest)), isSmall = stage.hasSmallSigns(rest)
        let points = road.points.map(fit.point), room = stage.signRoom(rest, isMirrored: false)
        let stops = way.towns.indices.map { points[$0 * 40] }
        for read in stops.indices {
            let places = RoadSigns.places(
                of: stops.enumerated().map { index, point in
                    let line = index == read ? 2 * RoadSigns.ring : 0
                    return RoadSigns.Spot(
                        id: index, point: point,
                        sign: CGSize(width: (isSmall ? 58 : 104) + line, height: (isSmall ? 28 : 34) + line))
                },
                read: read, road: points, in: room, isSmall: isSmall)
            let own = try #require(places[read], "\(way) \(rest) read \(read)")
            #expect(!zip(points, points.dropFirst()).contains { own.isCrossed(from: $0, to: $1) })
            // Both ends of the ring are at one place, where a small map has no room for all.
            #expect(way == .ring || places[0] != nil && places[stops.count - 1] != nil)
            #expect(places.count >= stops.count - (way == .ring ? 2 : 1), "\(way) \(rest) read \(read)")
            for (id, place) in places {
                let isElsewhere = place.isNearer(to: stops, than: stops[id])
                #expect(!isElsewhere || id == read && way == .ring, "\(way) \(rest) read \(read): the sign of \(id)")
                #expect(places.allSatisfy { $0.key == id || !$0.value.intersects(place) })
            }
        }
    }

    @Test func aStopThatIsNotSeenHasNoSignEvenWhenItIsRead() {
        #expect(places([spot(0, 200, 700)], read: 0).isEmpty)
    }

    @Test func largerWordsStandFurtherFromTheirStop() throws {
        let large = RoadSigns.Spot(id: 0, point: CGPoint(x: 200, y: 300), sign: CGSize(width: 140, height: 46))
        let across = [CGPoint(x: 0, y: 300), CGPoint(x: 402, y: 300)]
        let place = try #require(places([large], road: across)[0])
        #expect(place.distance(to: large.point) == 15)
    }
}
