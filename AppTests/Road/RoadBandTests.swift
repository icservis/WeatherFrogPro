import CoreGraphics
import Testing
import WeatherFrogKit

struct RoadBandTests {
    private func line(_ stops: [(Double, Double?)], isMirrored: Bool = false) -> RoadLine {
        RoadLine(
            stops: stops.map { .init(share: $0.0, celsius: $0.1) }, size: CGSize(width: 402, height: 250),
            isMirrored: isMirrored)
    }

    // MARK: Skies

    @Test func theSkiesOfTheDrawing() {
        let pieces = RoadSkyPiece.all(of: line([(0, 4), (0.5, 1), (1, -3)]))
        #expect(pieces.map(\.left) == [0.0, 91.5, 258.5] as [CGFloat])
        #expect(pieces.map(\.right) == [143.5, 310.5, 402.0] as [CGFloat])
        // Each fades into the one before, on which it lies.
        #expect(pieces.map(\.leftFade) == [0, 52, 52] && pieces.map(\.rightFade) == [0, 0, 0])
    }

    @Test func mirroredTheyBeginAtTheRight() {
        let pieces = RoadSkyPiece.all(of: line([(0, 4), (0.5, 1), (1, -3)], isMirrored: true))
        #expect(pieces.first?.right == 402 && pieces.last?.left == 0)
        #expect(pieces.map(\.rightFade) == [0, 52, 52] && pieces.map(\.leftFade) == [0, 0, 0])
    }

    @Test func besideAStopWithoutWeatherTheyRunOut() {
        let pieces = RoadSkyPiece.all(of: line([(0, 4), (0.5, nil), (1, -3)]))
        #expect(pieces.map(\.stop) == [0, 2])
        #expect(pieces[0].rightFade == 52 && pieces[1].leftFade == 52)
        // One between two of them has no more room to fade than it has.
        let alone = RoadSkyPiece.all(of: line([(0, nil), (0.5, 4), (0.55, nil), (1, nil)]))
        #expect(alone.count == 1 && alone[0].leftFade + alone[0].rightFade <= alone[0].width)
        #expect(RoadSkyPiece.all(of: line([(0, nil), (1, nil)])).isEmpty)
    }

    // MARK: The line

    @Test func theLineIsDottedPastAStopWithoutWeather() {
        let stretches = [
            RoadStretch(shares: 0...0.25, hazard: .dry), RoadStretch(shares: 0.25...0.5, hazard: .snow),
            RoadStretch(shares: 0.5...0.75, hazard: nil), RoadStretch(shares: 0.75...1, hazard: .dry),
        ]
        #expect(RoadLinePiece.all(of: stretches, gaps: [0.4...0.9]) == [
            RoadLinePiece(shares: 0...0.25, hazard: .dry, isDotted: false),
            RoadLinePiece(shares: 0.25...0.4, hazard: .snow, isDotted: false),
            RoadLinePiece(shares: 0.4...0.5, hazard: .snow, isDotted: true),
            RoadLinePiece(shares: 0.5...0.75, hazard: nil, isDotted: true),
            RoadLinePiece(shares: 0.75...0.9, hazard: .dry, isDotted: true),
            RoadLinePiece(shares: 0.9...1, hazard: .dry, isDotted: false),
        ])
        #expect(RoadLinePiece.all(of: stretches, gaps: []).allSatisfy { !$0.isDotted })
    }

    @Test(arguments: RoadSamples.Weather.allCases)
    func itsPiecesMakeTheWholeRoad(_ weather: RoadSamples.Weather) throws {
        let drive = try #require(RoadSamples.drive(.long, weather))
        let line = line(drive.stops.map { ($0.stop.share, $0.reading?.hour.temperature) })
        let pieces = RoadLinePiece.all(of: RoadStretch.all(of: drive), gaps: line.gaps)
        #expect(pieces.first?.shares.lowerBound == 0 && pieces.last?.shares.upperBound == 1)
        #expect(zip(pieces, pieces.dropFirst()).allSatisfy { $0.shares.upperBound == $1.shares.lowerBound })
        #expect(pieces.contains(where: \.isDotted) == drive.stops.contains { $0.reading == nil })
    }

    @Test func aFingerNeverReadsBetweenTwoStops() {
        let line = line([(0, 4), (0.5, 1), (1, -3)])
        #expect(line.stop(at: 0) == 0 && line.stop(at: 117) == 0 && line.stop(at: 118) == 1 && line.stop(at: 400) == 2)
        let mirrored = self.line([(0, 4), (0.5, 1), (1, -3)], isMirrored: true)
        #expect(mirrored.stop(at: 0) == 2 && mirrored.stop(at: 400) == 0)
    }
}
