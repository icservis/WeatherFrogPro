import CoreGraphics
import Testing

/// The page in windows that are wide, low or an iPad's.
struct RoadWideStageTests {
    private static let pad = RoadStage(size: CGSize(width: 1194, height: 834), safeTop: 24, safeBottom: 20)
    private static let mac = RoadStage(
        size: CGSize(width: 1200, height: 800), safeTop: 28, safeBottom: 0, isMac: true)
    private static let upright = RoadStage(size: CGSize(width: 834, height: 1194), safeTop: 24, safeBottom: 20)
    private static let narrow = RoadStage(
        size: CGSize(width: 600, height: 900), safeTop: 28, safeBottom: 0, isMac: true)
    private static let phone = RoadStage(
        size: CGSize(width: 874, height: 402), safeTop: 0, safeBottom: 21,
        safeSides: PageSides(leading: 62, trailing: 62))

    private static let beside = [
        pad, mac, phone,
        RoadStage(size: CGSize(width: 1024, height: 700), safeTop: 28, safeBottom: 0, isMac: true),
        RoadStage(size: CGSize(width: 1376, height: 1032), safeTop: 24, safeBottom: 20),
        RoadStage(size: CGSize(width: 700, height: 660), safeTop: 28, safeBottom: 0, isMac: true),
        RoadStage(size: CGSize(width: 667, height: 375), safeTop: 0, safeBottom: 0),
    ]
    private static let across = [
        upright, narrow, RoadStage(size: CGSize(width: 744, height: 1133), safeTop: 24, safeBottom: 20),
    ]

    @Test(arguments: [
        (CGSize(width: 402, height: 874), RoadStage.Arrangement.phone),
        (CGSize(width: 499, height: 900), .phone), (CGSize(width: 500, height: 900), .across),
        (CGSize(width: 699, height: 600), .across), (CGSize(width: 700, height: 699), .beside),
        (CGSize(width: 700, height: 700), .across), (CGSize(width: 834, height: 1194), .across),
        (CGSize(width: 667, height: 375), .beside), (CGSize(width: 360, height: 480), .phone),
        (CGSize(width: 550, height: 480), .across),
    ])
    func theWindowDecidesWhereTheSheetStands(_ size: CGSize, _ arrangement: RoadStage.Arrangement) {
        #expect(RoadStage(size: size, safeTop: 24, safeBottom: 0).arrangement == arrangement)
    }

    @Test func besideTheRoadTheSheetIsAsHighAsItsContent() {
        var stage = Self.pad
        #expect(stage.sheet == (20, 402) && stage.edge(.low) == 286)
        #expect(stage.edge(.start) == 444 && stage.edge(.typing) == 90)
        // While a road is looked for no line needs room.
        stage.hasLine = false
        #expect(stage.edge(.low) == 526)
        (stage.hasLine, stage.content, stage.startContent) = (true, 900, 900)
        #expect(stage.edge(.low) == 90 && stage.edge(.start) == 90)
        #expect(Self.phone.sheet == (82, 340) && Self.phone.edge(.low) == 48)
        #expect(Self.phone.frog(edge: 48).width == 155 && Self.pad.frog(edge: 90).width == 236)
        #expect(Self.pad.besideSheet == PageSides(leading: 20, trailing: 772))
    }

    @Test(arguments: beside)
    func besideTheRoadNothingIsPulledAndTheSignsAreLarge(_ stage: RoadStage) {
        #expect(!stage.folds && stage.travel == 0 && stage.unfolded(.low) == 1)
        #expect(stage.ways(open: 0, isAtTop: true).isEmpty)
        #expect(!stage.hasSmallSigns(.low) && !stage.hasSmallSigns(.up))
        #expect(stage.road(.low) == stage.road(.up))
    }

    @Test(arguments: beside, RoadStage.Rest.allCases)
    func besideTheSheetIsRoomForTheRest(_ stage: RoadStage, _ rest: RoadStage.Rest) {
        let edge = stage.edge(rest), map = stage.map(edge: edge)
        let sheet = CGRect(
            x: stage.sheet.minX, y: edge, width: stage.sheet.width, height: stage.size.height - edge)
        let frog = stage.frogHead(edge: edge)
        #expect(frog.minY >= 8 && frog.minX > sheet.minX && frog.maxX < sheet.maxX)
        #expect(map.minX == sheet.maxX && map.maxX <= stage.size.width)
        for frame in [stage.close, stage.capsule, stage.mark(edge: edge), stage.road(rest)] {
            #expect(map.contains(frame))
        }
        #expect(stage.capsule.maxX < stage.close.minX && stage.capsule.minY == stage.close.minY)
        #expect(stage.capsule.width >= 180)
        let road = stage.road(rest)
        #expect(!road.intersects(stage.mark(edge: edge)) && road.minY > stage.headFoot)
        #expect(road.width >= 100 && road.height >= 200)
        #expect(stage.middle(rest).x == map.midX && map.contains(stage.middle(rest)))
        #expect(map.contains(stage.signRoom(rest, isMirrored: false).frame))
    }

    @Test func theButtonsStandWhereTheOtherPagesHaveThem() {
        let pairs = [
            (Self.pad, WideStage(size: Self.pad.size, hasPlacesOpen: false, isMac: false, safeTop: 24)),
            (Self.mac, WideStage(size: Self.mac.size, hasPlacesOpen: false, isMac: true, safeTop: 28)),
            (Self.phone, WideStage(
                size: Self.phone.size, hasPlacesOpen: false, isMac: false, bar: 62, lead: 62)),
        ]
        for (stage, wide) in pairs {
            #expect(stage.close.minY == wide.capsuleTop)
            #expect(stage.close.maxX == wide.page - wide.capsuleMargin)
        }
        #expect(Self.pad.capsule.midX == Self.pad.map(edge: 0).midX)
    }

    @Test func anUprightPadHasItAllOverAWiderMap() {
        let stage = Self.upright
        #expect(!stage.folds && stage.travel == 0 && !stage.hasSmallSigns(.up))
        #expect(stage.sheet == (0, 834) && stage.besideSheet.isEmpty)
        #expect(stage.edge(.low) == 646)
        #expect(stage.capsule.midX == 417 && stage.close.maxX == 806)
        // With less of the map it is put away and pulled as on a phone.
        #expect(Self.narrow.folds && Self.narrow.edge(.low) == 612 && Self.narrow.edge(.up) == 372)
        #expect(Self.narrow.hasSmallSigns(.up) && !Self.narrow.hasSmallSigns(.low))
    }

    @Test(arguments: across, RoadStage.Rest.allCases)
    func theFrogNeverComesUnderTheCross(_ stage: RoadStage, _ rest: RoadStage.Rest) {
        let edge = stage.edge(rest), frog = stage.frogHead(edge: edge)
        #expect(!frog.intersects(stage.close) && !frog.intersects(stage.capsule))
        #expect(!stage.mark(edge: edge).intersects(stage.capsule) && !stage.mark(edge: edge).intersects(frog))
    }

    @Test func aMirroredPageHasItsRoadAtTheOtherSide() {
        let stage = Self.pad, road = stage.onScreen(stage.road(.low), isMirrored: true)
        #expect(road.minX == 1194 - stage.road(.low).maxX && road.maxX < 1194 - 422)
        #expect(stage.signRoom(.low, isMirrored: true).frame.maxX == 764)
    }
}
