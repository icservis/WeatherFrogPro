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

    // MARK: Colours and keys

    @Test func theListButtonIsBlueWhereThatCanBeRead() {
        for backdrop in Backdrop.allCases {
            #expect(PlacesColumn.isToggleBlue(under: .weather(backdrop), isDark: true))
        }
        #expect(PlacesColumn.isToggleBlue(under: .weather(.sun), isDark: false))
        #expect(PlacesColumn.isToggleBlue(under: .weather(.cloud), isDark: false))
        #expect(!PlacesColumn.isToggleBlue(under: .weather(.night), isDark: false))
        #expect(!PlacesColumn.isToggleBlue(under: .weather(.rain), isDark: false))
        #expect(!PlacesColumn.isToggleBlue(under: .off, isDark: false))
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
}
