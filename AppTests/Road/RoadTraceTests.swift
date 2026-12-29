import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct RoadTraceTests {
    private let stage = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)

    /// As many points as a service sends for 1,000 km, with bends of every size.
    private static let long: Road? = {
        let count = 11_000
        return Road(
            track: (0..<count).map { index in
                let part = Double(index) / Double(count - 1)
                return (
                    latitude: 50 - 6.5 * part + 0.02 * sin(part * 700) + 0.004 * sin(part * 5_000),
                    longitude: 14.4 + 2 * part + 0.3 * sin(part * 9) + 0.02 * cos(part * 900))
            }, length: 1_035_000, duration: 35_400)
    }()

    /// How far the points of the road lie from the line that is drawn, at most.
    private func furthest(_ road: Road, from drawn: [RoadPoint], _ fit: RoadFit) -> CGFloat {
        var piece = 0
        let line = drawn.map(fit.point)
        return road.points.reduce(0) { most, point in
            while piece < drawn.count - 2, drawn[piece + 1].share < point.share { piece += 1 }
            return max(most, fit.point(of: point).distance(from: line[piece], to: line[piece + 1]))
        }
    }

    @Test(arguments: [1.0, 1.9, 8, 100])
    func noBendIsOffByMoreThanAPoint(_ closer: CGFloat) throws {
        let road = try #require(Self.long), opened = RoadFit(road, in: stage.road(.low))
        let first = road.points[0]
        let fit = RoadFit(
            latitude: first.latitude, longitude: first.longitude, at: .zero, scale: opened.scale * closer)
        let trace = RoadTrace(road, level: RoadTrace.level(fit))
        #expect(furthest(road, from: trace.points, fit) <= 0.5)
        #expect(trace.points.first == road.points.first && trace.points.last == road.points.last)
        // Cut into its colours it is off by a little more.
        let pieces = stride(from: 0.0, to: 1, by: 0.1).flatMap { trace.points(in: $0...min(1, $0 + 0.1)) }
        #expect(furthest(road, from: pieces, fit) <= 1)
    }

    @Test func fewPointsAreLeftAndSoon() throws {
        let road = try #require(Self.long), fit = RoadFit(road, in: stage.road(.low))
        let start = ContinuousClock.now
        let trace = RoadTrace(road, level: RoadTrace.level(fit))
        let time = ContinuousClock.now - start
        print("ROAD TRACE \(road.points.count) to \(trace.points.count) in \(time)")
        #expect(trace.points.count < 1_500)
        #expect(time < .seconds(1))
    }

    @Test func aLittleZoomingChangesNothing() {
        func level(_ scale: CGFloat) -> Int {
            RoadTrace.level(RoadFit(latitude: 50, longitude: 14, at: .zero, scale: scale))
        }
        #expect(level(65) == 7 && level(100) == 7 && level(128) == 7)
        #expect(level(129) == 8 && level(64) == 6)
    }

    @Test func aStraightRoadIsTwoPoints() throws {
        let road = try #require(Road(
            track: (0...100).map { (latitude: 50, longitude: 14 + Double($0) / 100) }, length: 70_000, duration: 3_000))
        #expect(RoadTrace(road, level: 20).points.count == 2)
    }
}
