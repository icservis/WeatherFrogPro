import Foundation
import Testing
@testable import WeatherFrogKit

/// With the list of towns that comes with the app.
struct RoadStopTests {
    private let towns: TownList
    private let prague: TimeZone

    init() throws {
        towns = try TownList()
        prague = try #require(TimeZone(identifier: "Europe/Prague"))
    }

    private func stops(_ road: Road, towns: TownList?) async -> [RoadStop] {
        await road.stops(startZone: prague, endZone: .gmt, towns: towns)
    }

    private func town(_ stop: RoadStop) -> Town? {
        if case .town(let town) = stop.name { town } else { nil }
    }

    @Test(arguments: [
        (0.02, 1), (0.66, 1), (2.0 / 3, 2), (1.0, 2), (2.2, 2), (2.4, 3), (4.6, 5), (10, 11), (30, 11), (1e300, 11),
    ] as [(Double, Int)])
    func howManyParts(hours: Double, parts: Int) async throws {
        let road = try madeRoad(from: RoadEnds.prague, to: RoadEnds.split, hours: hours)
        for list in [towns, nil] {
            let stops = await stops(road, towns: list)
            #expect(stops.map(\.id) == Array(0...parts))
            #expect(stops.first?.name == .start && stops.last?.name == .end)
            #expect(stops.first?.share == 0 && stops.last?.share == 1)
            #expect(stops.first?.timeZone == prague && stops.last?.timeZone == .gmt)
        }
    }

    @Test func aRoadOfOneKilometre() async throws {
        let road = try madeRoad(from: RoadEnds.prague, to: (50.099, 14.42), points: 2, length: 1000, hours: 0.03)
        #expect(await stops(road, towns: towns).map(\.name) == [.start, .end])
    }

    @Test func fromPragueToBrno() async throws {
        let road = try madeRoad(from: RoadEnds.prague, to: RoadEnds.brno, bend: 0.2, hours: 2.2)
        let middle = await stops(road, towns: towns)[1]
        #expect(town(middle)?.name == "Havlíčkův Brod")
        #expect(middle.timeZone == prague)
        #expect(abs(middle.share - 0.53) < 0.01)
    }

    /// Every road, whatever lies beside it.
    @Test(arguments: [
        (RoadEnds.prague, RoadEnds.split, 10.0), (RoadEnds.oslo, RoadEnds.trondheim, 7),
        (RoadEnds.split, RoadEnds.brno, 8),
        ((35.68, 139.70), (34.70, 135.50), 6), ((25.0, 0.0), (20.0, 10.0), 9), ((-17.7, 177.5), (-16.8, -179.9), 5),
    ] as [((Double, Double), (Double, Double), Double)])
    func whatHoldsForAll(from: (Double, Double), to: (Double, Double), hours: Double) async throws {
        let start = (latitude: from.0, longitude: from.1), end = (latitude: to.0, longitude: to.1)
        let road = try madeRoad(from: start, to: end, bend: 0.2, hours: hours)
        let stops = await stops(road, towns: towns)
        let parts = Double(stops.count - 1)
        var ends: Set<Int?> = []
        for place in [start, end] {
            ends.insert(try await towns.nearestTown(
                latitude: place.latitude, longitude: place.longitude, within: 20)?.id)
        }
        let names = stops.compactMap(town)
        #expect(Set(names.map(\.id)).count == names.count)
        for (index, stop) in stops.enumerated() {
            let point = road.point(at: stop.share)
            #expect(stop.coordinate == Coordinate(latitude: point.latitude, longitude: point.longitude))
            #expect(abs(stop.share * parts - Double(index)) <= 0.5001)
            if index > 0 { #expect((stop.share - stops[index - 1].share) * parts > 0.333) }
            guard let town = town(stop) else { continue }
            #expect(!ends.contains(town.id) && !town.isPartOfCity)
            #expect(stop.timeZone.identifier == TimeZone(identifier: town.timeZoneIdentifier)?.identifier)
            // Either the town is beside the road, or the stop is at its even place and the town not far.
            let away = TownList.distance(point.latitude, point.longitude, town.latitude, town.longitude)
            let isEven = abs(stop.share * parts - Double(index)) < 1e-9
            #expect(away <= (isEven ? 30 : 12.2), "\(town.name) \(away)")
        }
    }

    @Test func aBigTownBesideTheRoadIsAStop() async throws {
        let road = try madeRoad(from: RoadEnds.prague, to: RoadEnds.split, bend: 0.3, hours: 10)
        let names = await stops(road, towns: towns).compactMap(town).map(\.name)
        #expect(names.contains("Graz") && names.contains("Karlovac"))
    }

    /// Wherever they lie between two even places.
    @Test func noBigTownOnTheWayIsLeftOut() async throws {
        // The middles of the towns, joined by straight lines.
        let track: [(latitude: Double, longitude: Double)] = [
            RoadEnds.prague, RoadEnds.brno, (48.21, 16.37), (47.07, 15.44), (46.55, 15.65), (45.81, 15.98),
            RoadEnds.split,
        ]
        let road = try #require(Road(track: track, length: 900_000, duration: 9.5 * 3600))
        let names = await stops(road, towns: towns).compactMap(town).map(\.name)
        for name in ["Brno", "Vienna", "Graz", "Maribor", "Zagreb"] { #expect(names.contains(name), "\(names)") }
    }

    /// By its size, and once it is taken the next.
    @Test func theBiggestTownThatIsNotTaken() async throws {
        let road = try madeRoad(from: RoadEnds.prague, to: RoadEnds.brno, points: 100, hours: 2)
        let found = try #require(try await towns.biggestTown(along: road.points, within: 12, besides: []))
        #expect(found.town.name == "Prague")
        let next = try #require(try await towns.biggestTown(along: road.points, within: 12, besides: [found.town.id]))
        #expect(next.town.name == "Brno")
        #expect(next.nearest.share > 0.98)
        #expect(try await towns.biggestTown(along: [], within: 12, besides: []) == nil)
    }

    /// Fiji lies on both sides of the date line, and its towns are all west of it.
    @Test func townsAcrossTheDateLine() async throws {
        let road = try madeRoad(from: (-16.8, -179.9), to: (-16.43, 179.36), points: 100, hours: 2)
        let found = try #require(try await towns.biggestTown(along: road.points, within: 12, besides: []))
        #expect(found.town.countryCode == "FJ" && found.nearest.longitude > 0)
        let back = try madeRoad(from: (-16.43, 179.36), to: (-16.8, -179.9), points: 100, hours: 2)
        #expect(try await towns.biggestTown(along: back.points, within: 12, besides: [])?.town.id == found.town.id)
        #expect(await stops(road, towns: towns)[1].timeZone.identifier == "Pacific/Fiji")
    }

    @Test func withoutTownsTheStopsStandEvenly() async throws {
        let stops = await stops(try madeRoad(from: RoadEnds.prague, to: RoadEnds.split, hours: 3.6), towns: nil)
        #expect(stops.map(\.share) == [0, 0.25, 0.5, 0.75, 1])
        #expect(stops.map(\.name) == [.start, .unnamed, .unnamed, .unnamed, .end])
        #expect(stops.map(\.timeZone) == [prague, prague, .gmt, .gmt, .gmt])
    }

    /// In the desert the nearest town is too far away to give its name, but its clock is right.
    @Test func aTownFarAwayNamesNoStop() async throws {
        let stops = await stops(try madeRoad(from: (25, 0), to: (20, 10), hours: 9), towns: towns)
        #expect(stops.compactMap(town).map(\.name) == [])
        #expect(stops[6].name == .unnamed && stops[6].timeZone.identifier == "Africa/Algiers")
    }

    /// Measured on an M5: 5 ms, and 2 ms in a release build. The limit is the one of the plan.
    @Test func aLongRoadIsQuick() async throws {
        let road = try madeRoad(
            from: (48.86, 2.35), to: (52.40, 16.90), bend: 0.4, points: 11_000, length: 1_000_000, hours: 10)
        // The best of three, as other tests run beside this one.
        var best = Duration.seconds(60)
        for _ in 0..<3 {
            let start = ContinuousClock.now
            #expect(await stops(road, towns: towns).count == 12)
            best = min(best, ContinuousClock.now - start)
        }
        #expect(best < .milliseconds(300))
    }
}
