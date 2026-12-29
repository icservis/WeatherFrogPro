import CoreGraphics
import Testing

/// The page of a phone on its side while there is no chart, with and without what the system keeps free at both sides.
struct LyingStageTests {
    static let stages: [WideStage] = [(667, 375), (844, 390), (874, 402), (956, 440)].flatMap { width, height in
        // An iPhone SE keeps nothing free.
        (width == 667 ? [0] : [0, 59, 62]).map { side in
            var stage = WideStage(
                size: CGSize(width: width, height: height), hasPlacesOpen: false, isMac: false, bar: side, lead: side)
            stage.wordsFoot = stage.wordsTop + 118
            return stage
        }
    }

    @Test(arguments: stages, [SceneSign.question, .asleep, .dots])
    func wordsSignAndButtonsKeepOffTheSidesAndEachOther(stage: WideStage, sign: SceneSign) {
        let number = WideNumber(nil, on: stage, ranges: nil, words: [])
        let stand = WideSignStand(sign, on: stage, frogX: number.frogX)
        #expect(stage.start == stage.lead + stage.margin)
        #expect(stand.origin.x >= stage.start + stage.wordsWidth)
        // Of the dots only the foot is ink.
        let ink = sign == .dots ? stand.size.height * (1 - SignFigure.dots.height / SignFigure.dotsCap) : 0
        let top = stand.origin.y + ink
        #expect(top >= stage.wordsTop - 0.5)
        #expect(stand.origin.x + stand.size.width <= stage.page - stage.capsuleMargin - stage.capsuleWidth(3) + 0.5
            || top >= stage.capsuleTop + stage.capsuleHeight)
        #expect(number.frogX >= stage.lead && number.frogX + stage.frogWidth <= stage.page)
    }

    /// The field and two rows, 204 high with the air over them.
    @Test(arguments: stages)
    func theWaysToAPlaceNeedNoScrolling(stage: WideStage) {
        #expect(stage.height - stage.rim >= 204)
    }

    @Test(arguments: stages)
    func besideTheListThePageBeginsAtItsEnd(stage: WideStage) {
        var stage = stage
        stage.isPushed = true
        #expect(stage.placesWidth == 288 + stage.lead && stage.start == stage.margin)
    }

    /// Three lines, the last one as wide as it gets.
    @Test(arguments: stages, [CGFloat(180), 232])
    func besideTheListTheFrogIsWholeAndNotOnTheWords(stage: WideStage, width: CGFloat) {
        var stage = stage
        stage.isPushed = true
        let words = CGRect(x: stage.start, y: stage.wordsTop, width: width, height: 118)
        stage.wordsEnd = words.maxX
        let x = stage.frog(at: 400, beside: [words])
        #expect(x + 0.22 * stage.frogWidth >= words.maxX)
        #expect(stage.push + x + stage.frogWidth <= stage.size.width - stage.bar)
    }

    /// More than one strip can be seen, and half as much again of the towns over a keyboard.
    @Test(arguments: stages)
    func theListHasRoomForItsStrips(stage: WideStage) {
        let column = PlacesColumn(
            size: CGSize(width: stage.placesWidth, height: stage.height), lead: stage.lead, keyboard: 200,
            strips: 9, ways: 2, hasTiles: true)
        #expect(column.toggle.minX >= stage.lead && column.field.maxX <= column.size.width)
        #expect(column.field.width == PlacesColumn(size: CGSize(width: 288, height: 900)).field.width)
        #expect(stage.height - column.keyboard - column.answersTop >= 94)
        var rest = column
        rest.keyboard = 0
        #expect(rest.sight >= 1.4 * PlacesColumn.leastStrip)
    }

    @Test(arguments: stages, [CGFloat(0), 200])
    func theFormStandsBesideTheMap(stage: WideStage, keyboard: CGFloat) {
        let map = WideMapStage(stage: stage)
        let stand = MapFormStand(content: 290, map: map, keyboard: keyboard)
        #expect(map.isBeside && !map.hasRows)
        #expect(map.mapWidth >= 360 && map.sheet >= 290)
        #expect(stand.height + stand.lift == map.sheet)
        let bar = map.formWidth + stage.bar
        for isRightToLeft in [false, true] {
            let taken = map.taken(covered: stand.covered, isRightToLeft: isRightToLeft)
            let mark = stand.applesMark(width: stage.sheetWidth, lead: stage.lead, isRightToLeft: isRightToLeft)
            let middle = stand.middle(
                width: stage.sheetWidth, lead: stage.lead, bar: bar, isRightToLeft: isRightToLeft)
            #expect(!taken.contains { $0.intersects(mark) || $0.contains(middle) })
        }
    }
}
