import Foundation
import Testing
@testable import WeatherFrogKit

struct RoadTests {
    @Test func sharesFollowTheDistanceOnTheGround() throws {
        let equator = try #require(Road(track: [(0, 0), (0, 1), (0, 4)], length: 400_000, duration: 3600))
        #expect(equator.points.map { ($0.share * 100).rounded() } == [0, 25, 100])
        // Three degrees north and three east at 60° north, where a degree of longitude is half as long.
        let north = try #require(Road(track: [(57, 10), (60, 10), (60, 13)], length: 1, duration: 1))
        #expect(abs(north.points[1].share - 2.0 / 3) < 0.01)
    }

    @Test func aPointBetweenTwo() throws {
        let road = try #require(Road(track: [(0, 0), (0, 1), (0, 1), (0, 4)], length: 1, duration: 1))
        #expect(abs(road.point(at: 0.5).longitude - 2) < 0.001)
        #expect(abs(road.point(at: 0.125).longitude - 0.5) < 0.001)
        #expect(road.point(at: 0.5).share == 0.5)
        #expect(road.point(at: 0.25).longitude == 1)
        #expect(road.point(at: -1) == road.points[0])
        #expect(road.point(at: 2) == road.points[3])
        #expect(road.point(at: .nan) == road.points[0])
    }

    @Test func theDateLineIsNoWayAroundTheEarth() throws {
        let road = try #require(Road(track: [(-17, 179), (-17, -179)], length: 212_000, duration: 3600))
        #expect(abs(road.point(at: 0.25).longitude - 179.5) < 0.001)
        #expect(abs(road.point(at: 0.75).longitude + 179.5) < 0.001)
        // Some services count on beyond it.
        let same = try #require(Road(track: [(-17, 179), (-17, 181)], length: 212_000, duration: 3600))
        #expect(same == road)
    }

    @Test func whatIsNoRoad() {
        typealias Track = [(latitude: Double, longitude: Double)]
        let good: Track = [(50, 14), (51, 14)]
        #expect(Road(track: good, length: 1, duration: 1) != nil)
        let bad: [Track] = [[], [(50, 14)], [(50, 14), (50, 14)], [(50, 14), (.nan, 14)], [(50, 14), (50, .infinity)],
                            [(50, 14), (91, 14)]]
        for track in bad { #expect(Road(track: track, length: 1, duration: 1) == nil) }
        for number in [0, -1, Double.nan, .infinity] {
            #expect(Road(track: good, length: number, duration: 1) == nil)
            #expect(Road(track: good, length: 1, duration: number) == nil)
        }
    }
}
