import CoreGraphics
import Testing

struct GraphLineTests {
    private static let steps: [Double] = [21, 21, 22, 23, 23, 24, 26, 27, 27, 26, 24, 21, 18, 17, 17, 16, 15, 15]

    @Test func theCalmLineStaysWithinHalfADegree() {
        let calm = GraphLine.calmed(Self.steps)
        #expect(calm.count == Self.steps.count)
        #expect(calm.first == Self.steps.first)
        #expect(zip(calm, Self.steps).allSatisfy { abs($0 - $1) <= 0.5 + 1e-9 })
    }

    @Test(arguments: [[], [4], [4, 9]] as [[Double]])
    func aShortLineStaysAsItIs(_ temperatures: [Double]) {
        #expect(GraphLine.calmed(temperatures) == temperatures)
    }

    @Test func theLinePassesEveryHourAndNeverSwingsPastIt() {
        let points = Self.steps.enumerated().map { CGPoint(x: CGFloat($0) * 7.5, y: 200 - $1) }
        let line = GraphLine(pieces: [points])
        for (from, to) in zip(points, points.dropFirst()) {
            #expect(abs(line.y(at: from.x) - from.y) < 0.001)
            for step in 0...10 {
                let y = line.y(at: from.x + (to.x - from.x) * CGFloat(step) / 10)
                #expect(y >= min(from.y, to.y) - 0.001 && y <= max(from.y, to.y) + 0.001)
            }
        }
    }

    @Test func theEdgeGoesOnAcrossAGap() {
        let line = GraphLine(pieces: [
            [CGPoint(x: 100, y: 50), CGPoint(x: 110, y: 60)], [CGPoint(x: 140, y: 90), CGPoint(x: 150, y: 80)],
        ])
        #expect(line.y(at: 125) == 75)
        #expect(line.y(at: 0) == 50)
        #expect(line.y(at: 400) == 80)
        // Two pieces of line, but one edge from side to side.
        #expect(line.edge(400).boundingBoxOfPath.minX == 0)
        #expect(line.edge(400).boundingBoxOfPath.maxX == 400)
        #expect(line.path.boundingBoxOfPath == CGRect(x: 100, y: 50, width: 50, height: 40))
    }

    @Test func withoutHoursThereIsNothingToDraw() {
        let line = GraphLine(pieces: [[]])
        #expect(line.path.isEmpty)
        #expect(line.edge(400).isEmpty)
        #expect(line.y(at: 10) == 0)
    }
}
