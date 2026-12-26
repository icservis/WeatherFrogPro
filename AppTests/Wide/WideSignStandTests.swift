import CoreGraphics
import Testing

struct WideSignStandTests {
    private static let signs: [SceneSign] = [.dots, .asleep, .question]

    /// All windows of the drawings, and the least and the largest that show a wide page.
    private static let stages: [WideStage] = WideWindow.all.map(\.stage) + [
        WideStage(size: CGSize(width: 680, height: 480), hasPlacesOpen: false, isMac: true),
        WideStage(size: CGSize(width: 1000, height: 480), hasPlacesOpen: true, isMac: true),
        WideStage(size: CGSize(width: 834, height: 1000), hasPlacesOpen: false, isMac: false),
        WideStage(size: CGSize(width: 744, height: 1000), hasPlacesOpen: false, isMac: false),
        WideStage(size: CGSize(width: 1366, height: 1024), hasPlacesOpen: false, isMac: false),
        WideStage(size: CGSize(width: 1366, height: 1024), hasPlacesOpen: false, isMac: false, hasLargeText: true),
        WideStage(size: CGSize(width: 1000, height: 760), hasPlacesOpen: false, isMac: false, hasLargeText: true),
        WideStage(size: CGSize(width: 2560, height: 1300), hasPlacesOpen: true, isMac: true),
        WideStage(size: CGSize(width: 951, height: 669), hasPlacesOpen: false, isMac: false, bar: 84, fold: 475.5),
    ]

    /// Without weather the number is the short stroke that nobody sees, and the frog stands where it has him.
    private func frogX(_ stage: WideStage) -> CGFloat {
        WideNumber(nil, on: stage, ranges: nil, words: []).frogX
    }

    @Test(arguments: stages, signs)
    func aSignHasTheSkyForItself(stage: WideStage, sign: SceneSign) {
        for isMirrored in [false, true] {
            let stand = WideSignStand(sign, on: stage, frogX: frogX(stage), isMirrored: isMirrored)
            // Of the dots only the foot is ink.
            let top = sign == .dots ? stand.size.height * (1 - SignFigure.dots.height / SignFigure.dotsCap) : 0
            let ink = CGRect(
                x: stand.origin.x, y: stand.origin.y + top, width: stand.size.width, height: stand.size.height - top)
            #expect(ink.minX >= stage.margin + stage.wordsWidth + 21.9, "the words")
            #expect(ink.maxX <= stage.page - stage.margin + 0.1, "the page's end")
            #expect(ink.minY >= 44.9, "the top")
            #expect(ink.maxY <= stage.rim - 0.13 * stage.frogWidth, "the rim")
            let buttons = stage.capsuleWidth(stage.hasPlacesOpen ? 1 : 3)
            let capsule = CGRect(
                x: stage.page - stage.capsuleMargin - buttons, y: stage.capsuleTop, width: buttons,
                height: stage.capsuleHeight)
            #expect(!ink.intersects(capsule), "the buttons")
            if let band = stage.foldBand { #expect(ink.minX >= band.upperBound, "the fold") }
        }
    }

    /// Smaller than on the smallest phone it would say nothing.
    @Test(arguments: stages)
    func theLettersAreLarge(stage: WideStage) {
        for sign in [SceneSign.asleep, .question] {
            let least: CGFloat = stage.rim < 240 ? 85 : SceneLayout.leastSign
            #expect(WideSignStand(sign, on: stage, frogX: frogX(stage)).size.height >= least, "\(sign)")
        }
    }

    /// Also where everything else is mirrored.
    @Test(arguments: stages, [false, true])
    func theDotOfTheQuestionIsOverTheFrog(stage: WideStage, isMirrored: Bool) throws {
        let x = frogX(stage)
        let stand = WideSignStand(.question, on: stage, frogX: x, isMirrored: isMirrored)
        let ink = try #require(stand.figure).outline
        // What is left of it near its foot is the dot.
        let foot = stride(from: 0, to: stand.size.width, by: 0.25)
            .filter { ink.contains(CGPoint(x: $0, y: stand.size.height * 0.93)) }
        let dot = (try #require(foot.first) + (try #require(foot.last))) / 2
        let middle = stand.origin.x + (isMirrored ? stand.size.width - dot : dot)
        // Under the lowest sky it has no room there, and is still between his eyes.
        #expect(abs(middle - x - stage.frogWidth / 2) < (stage.rim > 200 ? 2 : 0.09 * stage.frogWidth))
    }

    @Test(arguments: stages)
    func zzzEndsBehindHisHead(stage: WideStage) {
        let x = frogX(stage), stand = WideSignStand(.asleep, on: stage, frogX: x)
        #expect(stand.origin.x < x + 0.5 * stage.frogWidth)
        #expect(stand.origin.x + stand.size.width > x + 0.3 * stage.frogWidth)
        #expect(stand.origin.y + stand.size.height == WideNumber.room(on: stage).maxY)
    }

    /// The table "Measured" has no sign. This is what stands beside a phone's: 230 high and as low as the number.
    @Test func onAnIPadTheSignIsAsHighAsTheNumber() {
        let stage = WideWindow.all[0].stage
        let stand = WideSignStand(.asleep, on: stage, frogX: frogX(stage))
        #expect(stand.origin.y == 45 && stand.size.height == 230)
    }
}
