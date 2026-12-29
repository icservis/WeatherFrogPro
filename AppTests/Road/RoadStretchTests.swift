import Foundation
import Testing
import WeatherFrogKit

struct RoadStretchTests {
    @Test func theColourChangesHalfwayBetweenTwoStops() throws {
        let drive = try #require(RoadSamples.drive(.normal))
        let pieces = RoadStretch.all(of: drive)
        // The last two are both dry, and one piece.
        #expect(pieces.map(\.hazard) == [.dry, .fog, .snow, .rain, .dry])
        #expect(pieces.first?.shares.lowerBound == 0 && pieces.last?.shares.upperBound == 1)
        #expect(abs(pieces[1].shares.lowerBound - 55.0 / 295 / 2) < 0.0001)
        for (one, next) in zip(pieces, pieces.dropFirst()) { #expect(one.shares.upperBound == next.shares.lowerBound) }
    }

    @Test func withoutWeatherAPieceHasNone() throws {
        let coming = try #require(RoadSamples.drive(.normal, .coming))
        #expect(RoadStretch.all(of: coming) == [RoadStretch(shares: 0...1, hazard: nil)])
        let partly = try #require(RoadSamples.drive(.normal, .partly))
        #expect(RoadStretch.all(of: partly).map(\.hazard) == [.dry, .fog, .snow, .rain, nil, .dry])
    }

    @Test func thePiecesMeetOnTheRoad() throws {
        let drive = try #require(RoadSamples.drive(.long)), road = drive.trip.road
        let pieces = RoadStretch.all(of: drive).map { $0.points(of: road) }
        for (one, next) in zip(pieces, pieces.dropFirst()) { #expect(one.last == next.first) }
        #expect(pieces.first?.first == road.points.first && pieces.last?.last == road.points.last)
        for piece in pieces { #expect(piece.map(\.share) == piece.map(\.share).sorted()) }
    }
}
