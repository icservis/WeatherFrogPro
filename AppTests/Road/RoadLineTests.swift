import CoreGraphics
import Testing

struct RoadLineTests {
    /// The symbols, 43 over it, begin where the sky has faded in, and the names, 86 under it, end before the edge.
    @Test(arguments: [RoadStage.usualBand, RoadStage.leastBand])
    func aLowBandHasRoomForAll(_ height: CGFloat) {
        let line = RoadLine(
            stops: [.init(share: 0, celsius: 10), .init(share: 1, celsius: 0)], size: CGSize(width: 402, height: height))
        #expect(line.top - 43 >= 24 && line.low + 86 <= height - 7)
        // It still looks like a line that rises and falls.
        #expect(line.low - line.top >= 48)
    }

    private func line(_ stops: [(Double, Double?)], isMirrored: Bool = false) -> RoadLine {
        RoadLine(
            stops: stops.map { .init(share: $0.0, celsius: $0.1) }, size: CGSize(width: 402, height: 250),
            isMirrored: isMirrored)
    }

    @Test func theLineOfTheDrawing() {
        let line = line([(0, 4), (0.195, 1), (0.32, -1), (0.55, 2), (0.82, 5), (1, -3)])
        #expect(line.x(0) == 34 && line.x(1) == 368)
        #expect(line.y(-3) == 146 && abs(line.y(5) - 88.4) < 0.001)
        #expect(line.gaps.isEmpty)
        #expect(line.y(atShare: 0.32) == line.y(-1))
        #expect(self.line([(0, 4), (1, 5)], isMirrored: true).x(0) == 368)
    }

    @Test func aSmallChangeIsNoMountain() {
        let line = line([(0, 4), (1, 6)])
        // Two degrees of the six that it covers, in the middle.
        #expect(abs(line.y(4) - line.y(6) - 57.6 / 3) < 0.001)
        #expect(abs((line.y(4) + line.y(6)) / 2 - 117.2) < 0.001)
        #expect(abs(self.line([(0, 4), (1, 4)]).y(4) - 117.2) < 0.001)
    }

    @Test func betweenTwoStopsItNeverGoesBeyondThem() {
        let line = line([(0, 0), (0.5, 10), (1, 3)])
        for share in stride(from: 0.0, through: 1, by: 0.01) {
            #expect((line.y(10) - 0.001...line.y(0) + 0.001).contains(line.y(atShare: share)))
        }
        #expect(abs(line.y(atShare: 0.25) - line.y(5)) < 0.001)
    }

    @Test func pastAStopWithoutWeatherItIsDotted() {
        #expect(line([(0, 4), (0.3, nil), (0.6, 2), (1, 5)]).gaps == [0...0.6])
        #expect(line([(0, 4), (0.3, nil), (0.6, nil), (1, 5)]).gaps == [0...1])
        #expect(line([(0, 4), (0.3, 2), (0.6, 2), (1, nil)]).gaps == [0.6...1])
        #expect(line([(0, nil), (0.3, 2), (0.6, nil), (1, 3)]).gaps == [0...0.3, 0.3...1])
        let empty = line([(0, nil), (1, nil)])
        #expect(empty.gaps == [0...1] && empty.y(atShare: 0) == empty.y(atShare: 1))
        // Level up to an end that is not known.
        let late = line([(0, 4), (0.5, 2), (1, nil)])
        #expect(late.y(atShare: 1) == late.y(2))
    }

    @Test func aFingerMeansTheNearestStop() {
        let stops: [(Double, Double?)] = [(0, 4), (0.2, 1), (1, 2)]
        #expect(line(stops).stop(at: 0) == 0 && line(stops).stop(at: 75) == 1 && line(stops).stop(at: 402) == 2)
        #expect(line(stops, isMirrored: true).stop(at: 402) == 0)
        #expect(line([]).stop(at: 0) == nil)
    }

    @Test func aPieceBeginsAndEndsWhereItIsAsked() {
        let line = line([(0, 4), (0.5, 1), (1, 2)])
        let points = line.points(0.25...0.75)
        #expect(points.first == line.point(0.25) && points.last == line.point(0.75) && points.count > 80)
    }

    @Test func theLineThinsOutByDistance() {
        let places: [CGFloat] = [34, 99, 141, 218, 308, 368]
        #expect(RoadThinning.shown(places, read: 2, apart: RoadThinning.signs) == [0, 1, 2, 3, 4, 5])
        // The read one first, so the one before it has no room.
        #expect(RoadThinning.shown(places, read: 2, apart: RoadThinning.names) == [0, 2, 3, 5])
        #expect(RoadThinning.shown(places, read: nil, apart: RoadThinning.names) == [0, 1, 3, 5])
        // Close to an end it takes the room of the end.
        #expect(RoadThinning.shown(places, read: 4, apart: RoadThinning.names) == [0, 1, 3, 4])
        #expect(RoadThinning.shown([], read: nil, apart: 34).isEmpty)
        #expect(RoadThinning.shown([34], read: 7, apart: 34) == [0])
    }

    @Test func theNamesOfTheDrawingStandUnderTheirStops() {
        let places: [CGFloat] = [34, 99, 218, 368]
        let rooms = RoadThinning.rooms(places, wanted: [40, 32, 24, 62], in: 402)
        let middles = rooms.map { ($0.lowerBound + $0.upperBound) / 2 }
        #expect(middles == [36, 99, 218, 366])
        #expect(rooms.map { $0.upperBound - $0.lowerBound } == [40, 32, 24, 62])
    }

    @Test func aLongNameGoesToWhereThereIsRoom() {
        // Both ends are longer than their halves, and the one between them needs little.
        let ends = RoadThinning.rooms([34, 201, 368], wanted: [120, 30, 120], in: 402)
        #expect(ends == [3...123, 186...216, 279...399])
        // Nowhere wide enough: narrower, and still none on another.
        for wanted in [[90, 90, 90, 90, 90], [20, 140, 20, 140, 20], [200, 10, 200, 10, 200]] as [[CGFloat]] {
            let rooms = RoadThinning.rooms([34, 99, 165, 240, 368], wanted: wanted, in: 402)
            #expect(rooms[0].lowerBound >= 3 && rooms[4].upperBound <= 399)
            #expect(zip(rooms, rooms.dropFirst()).allSatisfy { $1.lowerBound - $0.upperBound >= 3.99 })
            #expect(zip(rooms, wanted).allSatisfy { $0.upperBound - $0.lowerBound <= $1 })
        }
        #expect(RoadThinning.rooms([], wanted: [], in: 402).isEmpty)
    }

    @Test func degreesGoDownBesideASteepFall() {
        let calm = line([(0, 4), (0.195, 1), (0.32, -1), (0.55, 2), (0.82, 5), (1, -3)])
        #expect(calm.stops.allSatisfy { calm.drop(at: calm.point($0.share)) == 0 })
        let steep = line([(0, -12), (0.195, 38), (0.32, -12), (0.55, 38), (0.82, -12), (1, 38)])
        #expect(steep.drop(at: steep.point(0.195)) > 4 && steep.drop(at: steep.point(0.32)) == 0)
    }
}
