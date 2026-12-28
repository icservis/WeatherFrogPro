import CoreGraphics
import Testing
import WeatherFrogKit

struct GraphLineTests {
    private static let steps: [Double] = [21, 21, 22, 23, 23, 24, 26, 27, 27, 26, 24, 21, 18, 17, 17, 16, 15, 15]

    @Test func theCalmLineStaysWithinHalfADegree() {
        let calm = GraphLine.calmed(Self.steps)
        #expect(calm.count == Self.steps.count)
        #expect(calm.first == Self.steps.first)
        #expect(zip(calm, Self.steps).allSatisfy { abs($0 - $1) <= 0.5 + 1e-9 })
    }

    /// Days with level stretches, with one degree down and up again, and an even grey one.
    private static let days = [
        steps, [21, 22, 23, 24, 26, 27, 27, 26, 25, 23, 21, 20, 18, 16, 17, 16, 16, 15, 15, 15, 16, 17, 19, 21, 22, 24],
        [7, 7, 6, 6, 6, 6, 6, 6, 6, 7, 9, 9, 9, 9, 9, 9, 8, 6, 6, 6], [8, 8, 8, 8, 8], [5, 6, 5, 6, 5, 6, 5],
        [-9, -9, -10, -11, -11, -12, -17, -17, -16, -16, -15],
    ]

    /// It bends evenly: the curvature before an hour is that after it, so that no kink can be seen.
    @Test(arguments: days) func theLineHasNoKinks(_ day: [Double]) {
        let line = Self.line(GraphLine.calmed(day))
        let step: CGFloat = 0.02
        func bend(_ x: CGFloat) -> CGFloat {
            (line.y(at: x - step) - 2 * line.y(at: x) + line.y(at: x + step)) / step / step
        }
        for hour in 1..<day.count - 1 {
            let x = CGFloat(hour)
            #expect(abs(bend(x - 1.5 * step) - bend(x + 1.5 * step)) < 0.3, "\(hour)")
        }
    }

    /// Between two hours as well it stays within half a degree of them, under a hill and over a valley.
    @Test(arguments: days) func theLineNeverGoesPastAHighestOrLowestHour(_ day: [Double]) throws {
        let line = Self.line(GraphLine.calmed(day))
        let (high, low) = (try #require(day.max()), try #require(day.min()))
        for x in stride(from: CGFloat(0), through: CGFloat(day.count - 1), by: 0.05) {
            let y = line.y(at: x)
            let (one, two) = (day[Int(x)], day[min(Int(x) + 1, day.count - 1)])
            #expect(y <= min(high, max(one, two) + 0.5) + 0.02 && y >= max(low, min(one, two) - 0.5) - 0.02, "\(x)")
        }
    }

    /// By day sky and paper are light, and a yellow line has little contrast with either. Its deep lower edge has it
    /// with the ground, which has the colour of the line as well. On dark paper its rim of light has it.
    @Test(arguments: SampleMood.allCases, [false, true])
    func theLineIsSeenAtEveryHour(_ mood: SampleMood, isDark: Bool) throws {
        let stage = HourStageTests.Window.upright.stage().graph
        let layout = try GraphLayoutTests.layout(mood, stage: stage, isDark: isDark)
        let (colors, paper) = (LineColors(layout: layout), Palette(layout.sky.backdrop, isDark: isDark).lit)
        for slot in stride(from: 0.0, through: 71, by: 0.5) {
            let (color, y) = (colors.color(slot), layout.line.y(at: stage.x(slot)))
            let edge = isDark ? layout.sky.rim(slot).color.mixed(.white, 0.45) : color.deepened(on: paper)
            // As the sheet is painted: less colour further down, and a little more close to the line.
            let share = (isDark ? 0.5 : 0.46) * (1 - (y - stage.top + 6) / (stage.hours - stage.top + 6))
            let contrast = edge.contrast(paper.covered(by: color, share + 0.13 * (1 - share)))
            #expect(contrast >= 3, "\(contrast) at \(slot) in \(mood)")
        }
    }

    private static func line(_ temperatures: [Double]) -> GraphLine {
        GraphLine(pieces: [temperatures.enumerated().map { CGPoint(x: CGFloat($0), y: $1) }])
    }

    @Test(arguments: [[], [4], [4, 9]] as [[Double]])
    func aShortLineStaysAsItIs(_ temperatures: [Double]) {
        #expect(GraphLine.calmed(temperatures) == temperatures)
    }

    /// It bends evenly, so between two hours it may be a little higher than both, as between two level ones on a hill.
    /// That it does not pass a highest hour is the work of `calmed`, see above.
    @Test func theLinePassesEveryHour() {
        let points = Self.steps.enumerated().map { CGPoint(x: CGFloat($0) * 7.5, y: 200 - $1) }
        let line = GraphLine(pieces: [points])
        for (from, to) in zip(points, points.dropFirst()) {
            #expect(abs(line.y(at: from.x) - from.y) < 0.001)
            #expect(abs(line.y(at: to.x) - to.y) < 0.001)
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
