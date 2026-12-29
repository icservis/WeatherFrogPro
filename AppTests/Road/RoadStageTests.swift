import CoreGraphics
import Testing

struct RoadStageTests {
    private static let drawn = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)

    /// Windows of phones upright, the last one beside another app.
    private static let windows = [
        RoadStage(size: CGSize(width: 375, height: 667), safeTop: 20, safeBottom: 0),
        RoadStage(size: CGSize(width: 390, height: 844), safeTop: 47, safeBottom: 34),
        RoadStage(size: CGSize(width: 393, height: 852), safeTop: 59, safeBottom: 34),
        drawn,
        RoadStage(size: CGSize(width: 420, height: 912), safeTop: 68, safeBottom: 34),
        RoadStage(size: CGSize(width: 440, height: 956), safeTop: 62, safeBottom: 34),
        RoadStage(size: CGSize(width: 466, height: 678), safeTop: 24, safeBottom: 21),
        RoadStage(size: CGSize(width: 320, height: 678), safeTop: 24, safeBottom: 21),
    ]

    @Test func thePhoneOfTheDrawingGetsItsMeasures() {
        let stage = Self.drawn
        #expect(stage.edge(.start) == 470)
        #expect(stage.edge(.low) == 552)
        #expect(stage.edge(.up) == 312)
        #expect(stage.close == CGRect(x: 16, y: 62, width: 44, height: 44))
        #expect(stage.capsule == CGRect(x: 88, y: 62, width: 226, height: 44))
        let frog = stage.frog(edge: 552)
        #expect(frog.width == 236 && frog.maxX == 402 - 18)
        // His chin is on the edge.
        #expect(abs(frog.minY + frog.height * 93.5 / 128 - 552) < 0.001)
        #expect(stage.mark(edge: 552).origin == CGPoint(x: 24, y: 528))
        #expect(stage.middle(.start) == CGPoint(x: 201, y: 260))
        #expect(stage.road(.low) == CGRect(x: 70, y: 140, width: 262, height: 300))
        #expect(stage.road(.up) == CGRect(x: 70, y: 128, width: 262, height: 126))
    }

    @Test(arguments: windows)
    func enoughOfTheMapStaysOverTheSheet(_ stage: RoadStage) {
        for rest in [RoadStage.Rest.start, .low, .up] {
            #expect(stage.edge(rest) >= RoadStage.leastMap)
            #expect(stage.edge(rest) < stage.size.height - 200)
        }
        #expect(stage.edge(.up) <= stage.edge(.low))
        #expect(stage.close.maxX < stage.capsule.minX)
    }

    @Test(arguments: windows)
    func applesMarkIsNeverCovered(_ stage: RoadStage) {
        for rest in RoadStage.Rest.allCases {
            let edge = stage.edge(rest), mark = stage.mark(edge: edge)
            #expect(mark.maxY <= edge && !mark.intersects(stage.close) && !mark.intersects(stage.capsule))
            #expect(!mark.intersects(stage.frogHead(edge: edge)))
            #expect(!stage.close.intersects(stage.frogHead(edge: edge)))
        }
    }

    @Test(arguments: windows)
    func theRoadIsFittedClearOfHeadAndFrog(_ stage: RoadStage) {
        for rest in [RoadStage.Rest.low, .up] {
            let road = stage.road(rest)
            #expect(road.minY > stage.headFoot && road.height >= 80)
            #expect(road.maxY < stage.frogHead(edge: stage.edge(rest)).minY)
        }
    }

    @Test func aHigherContentRaisesTheSheetUntilTheMapNeedsItsRoom() {
        var stage = Self.drawn
        stage.content = 332
        #expect(stage.edge(.low) == 508 && stage.edge(.up) == 270 && stage.travel == 238)
        stage.content = 900
        #expect(stage.edge(.low) == 270 && stage.travel == 0)
        #expect(stage.open(from: 0, moved: -100) == 0)
        stage.startContent = 500
        #expect(stage.edge(.start) == 340)
        // Less than usual does not lower it.
        stage.content = 200
        #expect(stage.edge(.low) == 552)
    }

    @Test func aLongNameWidensTheCapsuleUpToTheFreeRoom() {
        var stage = Self.drawn
        stage.capsuleWords = CGSize(width: 240, height: 40)
        #expect(stage.capsule == CGRect(x: 81, y: 62, width: 240, height: 44))
        stage.capsuleWords = CGSize(width: 900, height: 70)
        #expect(stage.capsule == CGRect(x: 72, y: 62, width: 258, height: 70))
        #expect(stage.headFoot == 132 && stage.road(.low).minY == 166)
    }

    @Test func whatLiesUnderTheLineStandsStillWhileItUnfolds() {
        let stage = Self.drawn
        for open in stride(from: CGFloat(0), through: 1, by: 0.125) {
            #expect(abs(stage.edge(open: open) + stage.room(open: open) - 552 - 18) < 0.001)
        }
    }

    @Test func theSheetFollowsTheFingerAndGoesOnToTheNearerEnd() {
        let stage = Self.drawn
        #expect(stage.open(from: 0, moved: -120) == 0.5)
        #expect(stage.open(from: 1, moved: 60) == 0.75)
        #expect(stage.open(from: 0, moved: 50) == 0 && stage.open(from: 1, moved: -50) == 1)
        #expect(stage.rest(open: 0.6, speed: 0) == .up && stage.rest(open: 0.4, speed: 0) == .low)
        // A quick finger means the end it goes to.
        #expect(stage.rest(open: 0.2, speed: -800) == .up && stage.rest(open: 0.8, speed: 800) == .low)
    }

    @Test func aSheetThatDoesNotFoldAlwaysShowsItsLine() {
        let stage = RoadStage(size: CGSize(width: 600, height: 1100), safeTop: 24, safeBottom: 20)
        #expect(stage.edge(.low) == stage.edge(.up) && stage.travel == 0)
    }

    @Test func aMirroredPageKeepsTheSignsFromTheOtherSide() {
        let stage = Self.drawn
        let (plain, mirrored) = (stage.signRoom(.low, isMirrored: false), stage.signRoom(.low, isMirrored: true))
        #expect(plain.frame == mirrored.frame && plain.frame == CGRect(x: 8, y: 112, width: 386, height: 408))
        #expect(plain.taken.map(\.integral).contains(CGRect(x: 192, y: 496, width: 160, height: 60)))
        #expect(mirrored.taken.map(\.integral).contains(CGRect(x: 50, y: 496, width: 160, height: 60)))
        #expect(mirrored.taken.contains(CGRect(x: 342, y: 62, width: 44, height: 44)))
    }
}
