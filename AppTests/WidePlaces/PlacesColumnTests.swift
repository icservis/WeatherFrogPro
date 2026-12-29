import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

/// The windows in which the column stands, with the bar of an iPad where there is one.
private let columns: [PlacesColumn] = [
    (1194, 834, false), (1366, 1024, false), (834, 1194, false), (744, 1133, false), (1133, 744, false),
    (669, 951, false), (1440, 900, true), (980, 760, true), (680, 760, true), (1000, 480, true),
].map { _, height, isMac in
    PlacesColumn(size: CGSize(width: 288, height: height), isMac: isMac, safeTop: isMac ? 0 : 24)
}

/// The same windows with the list beside the page or pushed in.
private let stages: [WideStage] = [
    (1194, 834, false), (1366, 1024, false), (834, 1194, false), (744, 1133, false), (1440, 900, true),
    (980, 760, true), (680, 760, true),
].map { width, height, isMac in
    var stage = WideStage(
        size: CGSize(width: width, height: height), hasPlacesOpen: width >= 1000, isMac: isMac,
        safeTop: isMac ? 0 : 24)
    stage.wordsFoot = stage.wordsTop + 118
    stage.isPushed = width < 1000
    return stage
}

/// Clear glass as it was measured on pictures of the simulator, in sRGB. In the light it lifts the sky by 44 % to 54 %
/// to white, in the dark half of it is its own tint, a little lighter.
private func glass(over sky: LinearColor, isDark: Bool) -> LinearColor {
    func mix(_ part: KeyPath<LinearColor, Double>, _ tint: Double) -> Double {
        let light = sky[keyPath: part]
        let value = light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055
        let mixed = isDark ? (value + tint) / 2 + 0.02 : value * 0.55 + 0.45
        return mixed <= 0.04045 ? mixed / 12.92 : pow((mixed + 0.055) / 1.055, 2.4)
    }
    return LinearColor(red: mix(\.red, 0.275), green: mix(\.green, 0.322), blue: mix(\.blue, 0.376))
}

/// As WCAG counts it.
private func contrast(_ one: LinearColor, _ other: LinearColor) -> Double {
    func light(_ color: LinearColor) -> Double { 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue }
    let (high, low) = (max(light(one), light(other)), min(light(one), light(other)))
    return (high + 0.05) / (low + 0.05)
}

struct PlacesColumnTests {
    private func column(
        height: CGFloat = 834, isMac: Bool = false, strips: Int, bands: Int = 0, ways: Int = 3, scale: CGFloat = 1
    ) -> PlacesColumn {
        PlacesColumn(
            size: CGSize(width: 288, height: height), isMac: isMac, safeTop: isMac ? 0 : 24, strips: strips,
            bands: bands, ways: ways, scale: scale)
    }

    // MARK: As drawn

    @Test func anIPadHasTheListButtonBesideTheField() {
        let column = column(strips: 7, bands: 1)
        #expect(column.toggle == CGRect(x: 16, y: 36, width: 44, height: 44))
        #expect(column.field == CGRect(x: 70, y: 36, width: 204, height: 44))
        #expect(column.title == 92)
        #expect(column.first == 122)
        #expect(column.answersTop == 96)
    }

    @Test func aMacHasTheListButtonInTheTitleRow() {
        let column = column(height: 760, isMac: true, strips: 7, bands: 1, ways: 2)
        #expect(column.toggle == CGRect(x: 228, y: 8, width: 44, height: 36))
        #expect(column.field == CGRect(x: 16, y: 54, width: 258, height: 36))
        #expect(column.title == 102)
        #expect(column.first == 132)
        #expect(column.answersTop == 104)
    }

    @Test func thePicturesTakeNothingFromAFewPlaces() {
        for strips in 1...12 {
            // The map as a row among the others, as it was drawn at first.
            let plain = column(strips: strips, bands: 1)
            var tiles = column(strips: strips, bands: 1, ways: 2)
            tiles.hasTiles = true
            #expect(strips > 5 || tiles.stripHeight == plain.stripHeight)
            // Nor do more of them scroll before their words would touch.
            #expect(tiles.stripHeight == PlacesColumn.leastStrip
                || tiles.first + tiles.stripHeight * CGFloat(strips) + tiles.bandHeight <= tiles.floor + 0.01)
        }
    }

    /// Over the pictures and the settings the words of two places are whole there, with the title of a group between.
    /// Only the smallest phones, 375 high, have no room for that.
    @Test(arguments: [CGFloat(390), 393, 402, 440])
    func onAPhoneOnItsSideThePicturesLeaveTwoPlaces(height: CGFloat) {
        let column = PlacesColumn(
            size: CGSize(width: 350, height: height), strips: 4, bands: 1, ways: 1, hasTiles: true)
        let words = column.stripHeight + column.bandHeight + column.wordsFoot
        #expect(PlacesColumn.opacity(ofLine: words, sight: column.sight) == 1)
    }

    /// Usual words with a sentence about the location.
    @Test(arguments: [CGFloat(480), 532, 834, 1400], [false, true])
    func anOrdinaryLowSheetIsSeenWhole(height: CGFloat, isMac: Bool) {
        let column = PlacesColumn(
            size: CGSize(width: 288, height: height), isMac: isMac, strips: 4, ways: 2, hasTiles: true,
            lowHeight: isMac ? 252 : 272)
        #expect(!column.hasScrollingFoot)
    }

    /// Large words, a sentence about the location and the pictures in rows of their own, in the lowest window.
    @Test(arguments: [CGFloat(480), 500, 540, 900])
    func aLowSheetThatIsTooHighScrollsAndLeavesOnePlace(height: CGFloat) {
        var column = PlacesColumn(
            size: CGSize(width: 288, height: height), strips: 4, ways: 2, hasTiles: true, scale: 1.35,
            lowHeight: 316)
        #expect(column.sight >= column.stripHeight)
        #expect(column.hasScrollingFoot == (height < 540))
        // The field for a new name must not be made anew under the hand that types.
        column.isRenaming = true
        #expect(!column.hasScrollingFoot)
    }

    @Test func aHigherStatusBarMovesTheColumnDown() {
        let column = PlacesColumn(size: CGSize(width: 288, height: 1000), safeTop: 44)
        #expect(column.toggle.minY == 48)
        #expect(column.first == 134)
    }

    @Test func sevenPlacesFillTheColumnDownToTheLowSheet() {
        let column = column(strips: 7, bands: 1)
        #expect(abs(column.stripHeight - 502.0 / 7) < 0.01)
        #expect(column.wordsTop == 13)
        #expect(abs(column.floor - 666) < 0.01)
        #expect(abs(column.listHeight - 584) < 0.01)
    }

    /// With few places the low sheet comes up under the last one.
    @Test func fewPlacesAreNoHigherThanSixWouldBe() {
        let column = column(strips: 2)
        #expect(abs(column.stripHeight - 502.0 / 6) < 0.01)
        #expect(abs(column.floor - (122 + 2 * 502.0 / 6)) < 0.01)
    }

    @Test func manyPlacesKeepTheirWordsApartAndScroll() {
        let column = column(strips: 20, bands: 1)
        #expect(column.stripHeight == PlacesColumn.leastStrip)
        #expect(column.wordsTop == 10)
        #expect(column.floor == 666)
    }

    @Test func withoutPlacesTheLowSheetIsAllThereIs() {
        let column = column(strips: 0)
        #expect(column.floor == column.first)
        #expect(column.listHeight == PlacesPlan.lap)
    }

    // MARK: In every window

    @Test(arguments: columns, [1, 1.2, 1.5])
    func nothingInTheHeadOverlaps(_ column: PlacesColumn, scale: CGFloat) {
        var column = column
        column.scale = scale
        #expect(!column.toggle.intersects(column.field))
        #expect(column.toggle.minX >= 0 && column.toggle.maxX <= column.size.width)
        #expect(column.field.maxX <= column.size.width)
        // Its title has a line of 20, and grows out of it to both sides.
        #expect(column.field.maxY <= column.title - 10 * (scale - 1))
        #expect(column.title + 20 + 10 * (scale - 1) <= column.first)
        #expect(column.field.maxY < column.answersTop)
    }

    @Test(arguments: columns, [1, 1.2, 1.5])
    func theWordsOfAStripFitIntoIt(_ column: PlacesColumn, scale: CGFloat) {
        var column = column
        column.scale = scale
        column.bands = 1
        for strips in 1...12 {
            column.strips = strips
            #expect(column.wordsTop >= 9)
            #expect(column.stripHeight >= column.wordsFoot + 9)
            #expect(column.stripHeight >= column.figureTop + PlacesColumn.figureHeight + 9)
        }
    }

    @Test(arguments: columns)
    func theLowSheetStaysInTheWindow(_ column: PlacesColumn) {
        var column = column
        for strips in 0...20 {
            column.strips = strips
            #expect(column.floor + 36 + 3 * PlacesColumn.wayHeight <= column.size.height + 0.01)
        }
    }

    // MARK: Measured, and with a keyboard

    @Test func whatWasMeasuredCountsMoreThanWhatWasPlanned() {
        var column = column(strips: 2)
        let planned = column.floor
        column.stripsHeight = 240
        #expect(column.floor == 362)
        #expect(column.floor > planned)
        column.lowHeight = 500
        #expect(column.floor == 334)
    }

    @Test func theLowSheetStandsOnTheKeyboard() {
        var column = column(strips: 7, bands: 1)
        let strip = column.stripHeight
        column.keyboard = 400
        column.lowHeight = 200
        #expect(column.floor == 234)
        // The strips keep their height, or everything would jump.
        #expect(column.stripHeight == strip)
    }

    @Test func aWindowTooLowForTheKeyboardHasNoNegativeList() {
        var column = column(height: 480, isMac: true, strips: 7, ways: 2)
        column.keyboard = 400
        #expect(column.listHeight >= PlacesPlan.lap)
        #expect(column.answersHeight >= 0)
    }

    @Test func theAnswersEndUnderTheEdgeOfTheKeyboard() {
        var column = column(strips: 7)
        #expect(column.answersTop + column.answersHeight == 834)
        #expect(column.answersFoot == 24)
        column.keyboard = 400
        #expect(column.answersTop + column.answersHeight == 474)
        #expect(column.answersFoot == 46)
    }

    // MARK: Scrolling

    private let tops = (0..<12).map { CGFloat($0) * 64 }

    @Test func aStripInSightMovesNothing() {
        let column = column(strips: 12)
        #expect(column.offset(toShow: 64...128, tops: tops) == 0)
        #expect(column.offset(toShow: 320...384, tops: tops, scrolled: 192) == 192)
    }

    @Test func aStripUnderTheLowSheetComesUpToAnEdge() {
        var column = column(strips: 12)
        column.stripsHeight = 12 * 64
        #expect(column.sight == 544)
        // 32 are missing, and the next edge is at 64.
        #expect(column.offset(toShow: 512...576, tops: tops) == 64)
    }

    @Test func theLastStripComesNoFurtherThanTheEndOfTheList() {
        var column = column(strips: 12)
        column.stripsHeight = 12 * 64
        #expect(column.offset(toShow: 704...768, tops: tops) == 224)
    }

    @Test func aStripAboveComesDownToTheTop() {
        #expect(column(strips: 12).offset(toShow: 64...128, tops: tops, scrolled: 192) == 64)
    }

    @Test func wordsAreGoneBeforeTheyAreCut() {
        #expect(PlacesColumn.opacity(of: 0...45, sight: 500) == 1)
        #expect(PlacesColumn.opacity(of: -2...43, sight: 500) == 0.5)
        #expect(PlacesColumn.opacity(of: -4...41, sight: 500) == 0)
        #expect(PlacesColumn.opacity(of: 457...502, sight: 500) == 0.5)
        #expect(PlacesColumn.opacity(of: 480...525, sight: 500) == 0)
    }

    /// Four lines over the low sheet that covers two of them, and there was no name.
    @Test func aHalfCoveredStripHasItsName() {
        func strip(at edge: CGFloat) -> Double {
            PlacesColumn.opacity(of: edge + 17...edge + 113, first: 24, top: 17, sight: 500)
        }
        #expect(strip(at: 380) == 1)
        #expect(strip(at: 459) == 1)
        #expect(strip(at: 461) == 0.5)
        #expect(strip(at: 463) == 0)
        // At the upper end all of it goes with the name.
        #expect(strip(at: -17) == 1)
        #expect(strip(at: -21) == 0)
        #expect(PlacesColumn.opacity(ofLine: 496, sight: 500) == 1)
        #expect(PlacesColumn.opacity(ofLine: 498, sight: 500) == 0.5)
        #expect(PlacesColumn.opacity(ofLine: 500, sight: 500) == 0)
        #expect(PlacesColumn.opacity(ofLine: 520, sight: 500) == 0)
    }

    /// Large words that cannot be whole stay until others have the room.
    @Test func wordsHigherThanTheListAreNotGone() {
        #expect(PlacesColumn.opacity(of: 17...160, top: 17, sight: 128) == 1)
        // Just as high as the list, but not under their edge.
        #expect(PlacesColumn.opacity(of: 17...137, top: 17, sight: 128) == 1)
        #expect(PlacesColumn.opacity(of: -40...103, top: 17, sight: 128) == 1)
        #expect(PlacesColumn.opacity(of: -120...23, top: 17, sight: 128) == 0)
        #expect(PlacesColumn.opacity(of: 110...253, top: 17, sight: 128) == 0)
        #expect(PlacesColumn.opacity(of: 17...160, top: 17, sight: -20) == 0)
    }

    @Test func aStripHigherThanTheListBeginsAtItsOwnEdge() {
        let column = lying(low: 218)
        #expect(column.sight == PlacesColumn.leastStrip)
        #expect(column.offset(toShow: 0...103, tops: [0, 103, 206]) == 0)
        #expect(column.offset(toShow: 103...206, tops: [0, 103, 206]) == 103)
    }

    // MARK: On a phone on its side

    /// The lowest one, with the low sheet as it was measured.
    private func lying(low: CGFloat, scale: CGFloat = 1) -> PlacesColumn {
        PlacesColumn(size: CGSize(width: 288, height: 375), strips: 7, scale: scale, stripsHeight: 721, lowHeight: low)
    }

    @Test(arguments: [168, 218, 320], [1, 1.35])
    func aPhoneOnItsSideKeepsAStripInSight(low: CGFloat, scale: CGFloat) {
        let column = lying(low: low, scale: scale)
        #expect(column.sight >= column.stripHeight)
        #expect(column.floor <= column.size.height - 100)
    }

    @Test func aNewNameHasTheRoomOverTheKeyboardOfAPhoneOnItsSideAlone() {
        var column = lying(low: 155)
        column.isRenaming = true
        #expect(!column.hasFormAlone && column.floor > column.first)
        column.keyboard = 206
        #expect(column.hasFormAlone && column.floor == 14)
        column.lowHeight = 240
        #expect(column.floor == 0)
        column.size.height = 834
        #expect(!column.hasFormAlone)
    }

    // MARK: Colours and keys

    @Test(arguments: Backdrop.allCases.map(PageSky.weather) + [.off])
    func theListButtonIsBlueWhereThatCanBeRead(_ sky: PageSky) {
        let hasLightSky = [.weather(.sun), .weather(.heat), .weather(.cloud)].contains(sky)
        #expect(sky.palette(isDark: false).isBlueOnSky == hasLightSky)
        #expect(sky.palette(isDark: true).isBlueOnSky == (sky != .weather(.heat)))
    }

    @Test(arguments: Backdrop.allCases.map(PageSky.weather) + [.off], [false, true])
    func whatStandsOnTheGlassCanBeRead(_ sky: PageSky, isDark: Bool) {
        let palette = sky.palette(isDark: isDark)
        let ink = palette.inkOnSky(isClear: true)
        let accent = palette.isBlueOnSky ? palette.blue : ink
        for stage in stages {
            let light = WideLight(stage, isMirrored: false)
            let column = PlacesColumn(
                size: CGSize(width: stage.placesWidth, height: stage.size.height), isMac: stage.isMac,
                safeTop: stage.safeTop)
            func worst(_ color: LinearColor, over frame: CGRect) -> Double {
                var worst = Double.infinity
                for x in stride(from: frame.minX, through: frame.maxX, by: 8) {
                    for y in stride(from: frame.minY, through: frame.maxY, by: 6) {
                        let place = light.place(x: x, y: y)
                        let light = SkyField.light(of: palette.sky, x: place.x, y: place.y)
                        worst = min(worst, contrast(color, glass(over: light, isDark: palette.clock == .dark)))
                    }
                }
                return worst
            }
            let (words, symbol) = (worst(ink, over: column.field), worst(accent, over: column.toggle))
            #expect(words >= 4.5, "\(words)")
            #expect(symbol >= 3, "\(symbol)")
            // The buttons at the end of the page.
            let width = stage.capsuleWidth(3)
            let capsule = CGRect(
                x: stage.page - stage.capsuleMargin - width, y: stage.capsuleTop, width: width,
                height: stage.capsuleHeight)
            let signs = worst(ink, over: capsule)
            #expect(signs >= 4.5, "\(signs)")
        }
    }

    /// Plain paper in the dark is dark over a hot sky too.
    @Test(arguments: Backdrop.allCases.map(PageSky.weather) + [.off], [false, true])
    func whatStandsOnPaperInPlaceOfGlassCanBeRead(_ sky: PageSky, isDark: Bool) {
        let palette = sky.palette(isDark: isDark)
        #expect(contrast(palette.inkOnSky(isClear: false), palette.paper) >= 4.5)
    }

    // MARK: What falls from the sky

    @Test func wordsOnTheSkyAreTheOpenStripTheTitleAndTheGlass() {
        let column = column(strips: 7, bands: 1)
        let strip = CGRect(x: 0, y: 200, width: 288, height: column.stripHeight + PlacesPlan.lap)
        let words = column.words(open: strip, hasTitle: true)
        #expect(words.prefix(2) == [column.toggle, column.field])
        #expect(words[2] == CGRect(x: 20, y: 92, width: 248, height: 20))
        #expect(words[3].minY == 213)
        #expect(abs(words[3].height - 45) < 0.01)
        #expect(column.words(open: nil, hasTitle: false) == [column.toggle, column.field])
    }

    /// Its words are gone by then, see `opacity`.
    @Test func anOpenStripThatIsCutHasNoWords() {
        let column = column(strips: 20, bands: 1)
        func count(at y: CGFloat) -> Int {
            let strip = CGRect(x: 0, y: y, width: 288, height: column.stripHeight + PlacesPlan.lap)
            return column.words(open: strip, hasTitle: false).count
        }
        #expect(count(at: column.first) == 3)
        #expect(count(at: column.first - 20) == 2)
        #expect(count(at: column.floor - 30) == 2)
    }

    // MARK: What is still wanted

    @Test func anotherPlaceIsOpenedOnlyWhileTheOldOneIsThere() {
        let ids = ["a", "b"]
        #expect(PlacesColumn.isChosen("b", after: "a", among: ids))
        // From the search for the current location, which has no place yet.
        #expect(PlacesColumn.isChosen("b", after: Place.hereID, among: ids))
        #expect(!PlacesColumn.isChosen("b", after: "gone", among: ids))
        #expect(!PlacesColumn.isChosen(Place.hereID, after: "a", among: ids))
        #expect(!PlacesColumn.isChosen(nil, after: "a", among: ids))
        #expect(!PlacesColumn.isChosen("a", after: nil, among: ids))
        #expect(!PlacesColumn.isChosen("a", after: "a", among: ids))
    }

    @Test func returnWaitsForTheAnswerToWhatIsTyped() {
        var key = TownReturn()
        let atOnce = (key.press(on: "brno", isAnswered: true), key.answer(to: "brno"))
        #expect(atOnce == (true, false))
        let later = (key.press(on: "brno", isAnswered: false), key.answer(to: "brno"), key.answer(to: "brno"))
        #expect(later == (false, true, false))
    }

    @Test func returnIsForgottenWhenMoreIsTyped() {
        var key = TownReturn()
        _ = key.press(on: "brn", isAnswered: false)
        key.type("brno")
        key.type("brn")
        let isWanted = key.answer(to: "brn")
        #expect(!isWanted)
    }

    @Test func arrowsWalkTheListAndStopAtItsEnds() {
        let ids = ["a", "b", "c"]
        #expect(PlacesColumn.next(1, from: "a", in: ids) == "b")
        #expect(PlacesColumn.next(1, from: "c", in: ids) == "c")
        #expect(PlacesColumn.next(-1, from: "a", in: ids) == "a")
        #expect(PlacesColumn.next(1, from: nil, in: ids) == "a")
        #expect(PlacesColumn.next(-1, from: "gone", in: ids) == "c")
        #expect(PlacesColumn.next(1, from: nil, in: [String]()) == nil)
    }

    /// Never over the buttons of the low sheet, nor under the keyboard.
    @Test(arguments: columns, 0...20)
    func theWayBackStandsUnderTheButtonsOrOverTheLastStrip(_ column: PlacesColumn, strips: Int) {
        var column = column
        (column.strips, column.bands) = (strips, strips > 3 ? 1 : 0)
        let low: CGFloat = 170
        column.lowHeight = low
        for keyboard in [0, 313] as [CGFloat] where column.size.height > 600 {
            column.keyboard = keyboard
            let height: CGFloat = 80
            let (foot, covers) = column.undo(height)
            let end = column.size.height - foot
            #expect(end <= column.size.height - keyboard)
            if covers == 0 {
                #expect(end - height >= column.floor + low)
            } else {
                #expect(end < column.floor && abs(column.floor - (end - height) - covers) < 0.01)
            }
        }
    }
}
