import CoreGraphics
import Testing

/// The table "Measured" of the drawings: light, sun, no day open.
struct WideWindow: Sendable, CustomTestStringConvertible {
    let name: String
    let size: CGSize
    let isMac: Bool
    let hasPlaces: Bool
    let bar: CGFloat
    let rim, frog, day, valuesX, markTop: CGFloat
    /// Where the number, high and low and the frog stand in the window.
    let number: CGRect
    let range: CGRect
    let frogX: CGFloat
    let capsule: CGRect

    var testDescription: String { name }

    var stage: WideStage {
        WideStage(size: size, hasPlacesOpen: hasPlaces, isMac: isMac, bar: bar)
    }

    static let all = [
        WideWindow(
            name: "iPad 1194 x 834", size: CGSize(width: 1194, height: 834), isMac: false, hasPlaces: true, bar: 0,
            rim: 330, frog: 380, day: 53.4, valuesX: 892, markTop: 780,
            number: CGRect(x: 697.6, y: 45, width: 355.6, height: 230),
            range: CGRect(x: 1008.5, y: 152.7, width: 62.6, height: 68), frogX: 753.6,
            capsule: CGRect(x: 1122, y: 36, width: 44, height: 44)),
        WideWindow(
            name: "iPad 834 x 1194", size: CGSize(width: 834, height: 1194), isMac: false, hasPlaces: false, bar: 0,
            rim: 473, frog: 380, day: 47.6, valuesX: 532, markTop: 1140,
            number: CGRect(x: 360.9, y: 254.5, width: 252.7, height: 163.5),
            range: CGRect(x: 582.5, y: 316.5, width: 62.6, height: 68), frogX: 342.4,
            capsule: CGRect(x: 650, y: 36, width: 156, height: 44)),
        WideWindow(
            name: "iPad 744 x 1133", size: CGSize(width: 744, height: 1133), isMac: false, hasPlaces: false, bar: 0,
            rim: 449, frog: 350, day: 49.4, valuesX: 538, markTop: 1079,
            number: CGRect(x: 280.8, y: 158.9, width: 371.2, height: 240.1),
            range: CGRect(x: 605.3, y: 271.3, width: 62.6, height: 68), frogX: 364,
            capsule: CGRect(x: 566, y: 36, width: 156, height: 44)),
        WideWindow(
            name: "iPad 1133 x 744", size: CGSize(width: 1133, height: 744), isMac: false, hasPlaces: true, bar: 0,
            rim: 240, frog: 312, day: 47.3, valuesX: 831, markTop: 690,
            number: CGRect(x: 732.1, y: 45, width: 231.9, height: 150),
            range: CGRect(x: 935.6, y: 114.5, width: 54.5, height: 52), frogX: 734.6,
            capsule: CGRect(x: 1061, y: 36, width: 44, height: 44)),
        WideWindow(
            name: "iPad 1024 x 768", size: CGSize(width: 1024, height: 768), isMac: false, hasPlaces: true, bar: 0,
            rim: 264, frog: 343, day: 47.2, valuesX: 818, markTop: 714,
            number: CGRect(x: 642.6, y: 45, width: 262.8, height: 170),
            range: CGRect(x: 872.9, y: 114.9, width: 62.6, height: 68), frogX: 651,
            capsule: CGRect(x: 958, y: 36, width: 44, height: 44)),
        WideWindow(
            name: "Mac 980 x 760", size: CGSize(width: 980, height: 760), isMac: true, hasPlaces: false, bar: 0,
            rim: 256, frog: 333, day: 62.2, valuesX: 678, markTop: 712,
            number: CGRect(x: 441.6, y: 45, width: 252, height: 163),
            range: CGRect(x: 662.5, y: 109.4, width: 62.6, height: 68), frogX: 447.5,
            capsule: CGRect(x: 808, y: 8, width: 144, height: 36)),
        WideWindow(
            name: "Mac 1000 x 760", size: CGSize(width: 1000, height: 760), isMac: true, hasPlaces: true, bar: 0,
            rim: 256, frog: 333, day: 45, valuesX: 796, markTop: 712,
            number: CGRect(x: 631.1, y: 45, width: 252, height: 163),
            range: CGRect(x: 852, y: 109.4, width: 62.6, height: 68), frogX: 637,
            capsule: CGRect(x: 934, y: 8, width: 44, height: 36)),
        WideWindow(
            name: "Mac 1440 x 900", size: CGSize(width: 1440, height: 900), isMac: true, hasPlaces: true, bar: 0,
            rim: 356, frog: 380, day: 76, valuesX: 1118, markTop: 852,
            number: CGRect(x: 810.8, y: 45, width: 395.8, height: 256),
            range: CGRect(x: 1156.6, y: 164.8, width: 62.6, height: 68), frogX: 895.9,
            capsule: CGRect(x: 1368, y: 8, width: 44, height: 36)),
        WideWindow(
            name: "Duo open 951 x 669", size: CGSize(width: 951, height: 669), isMac: false, hasPlaces: false, bar: 84,
            rim: 200, frog: 260, day: 50.9, valuesX: 565, markTop: 615,
            number: CGRect(x: 417.7, y: 45, width: 182.4, height: 118),
            range: CGRect(x: 578.2, y: 87.1, width: 54.5, height: 52), frogX: 412,
            capsule: CGRect(x: 683, y: 36, width: 156, height: 44)),
        WideWindow(
            name: "Mac 680 x 760", size: CGSize(width: 680, height: 760), isMac: true, hasPlaces: false, bar: 0,
            rim: 256, frog: 333, day: 45, valuesX: 494, markTop: 712,
            number: CGRect(x: 300.2, y: 91.7, width: 179.8, height: 116.3),
            range: CGRect(x: 458.4, y: 127.9, width: 54.5, height: 52), frogX: 253.9,
            capsule: CGRect(x: 514, y: 8, width: 144, height: 36)),
    ]
}

struct WideStageTests {
    @Test(arguments: WideWindow.all)
    func aWindowHasTheDrawnMeasures(_ window: WideWindow) {
        let stage = window.stage
        #expect(stage.rim == window.rim)
        #expect(stage.frogWidth == window.frog)
        #expect(abs(stage.dayWidth - window.day) < 0.06)
        #expect(abs(stage.origin + stage.valuesX - window.valuesX) < 1)
        #expect(stage.markTop == window.markTop)
        let width = stage.capsuleWidth(window.hasPlaces ? 1 : 3)
        #expect(width == window.capsule.width)
        #expect(stage.capsuleHeight == window.capsule.height && stage.capsuleTop == window.capsule.minY)
        #expect(stage.origin + stage.page - stage.capsuleMargin - width == window.capsule.minX)
    }

    @Test func theWordsStandUnderTheMacsOwnButtons() {
        #expect(WideWindow.all[5].stage.wordsTop == 58)
        #expect(WideWindow.all[6].stage.wordsTop == 36)
        // The row with the window's buttons is safe area on a Mac, and lies over the places.
        var mac = WideWindow.all[6].stage
        mac.safeTop = 52
        #expect(mac.wordsTop == 36)
        #expect(WideWindow.all[0].stage.wordsTop == 36)
    }

    @Test func aWarningBringsTheRimUp() {
        var stage = WideWindow.all[0].stage
        stage.warnings = 67
        #expect(stage.rim == 271)
        stage.warnings = 200
        #expect(stage.rim == 200)
    }

    @Test func theRimGoesDownForMoreWords() {
        var stage = WideWindow.all[8].stage
        stage.wordsFoot = 210
        #expect(stage.rim == 224)
        stage.hasSnow = true
        #expect(stage.rim == 232)
    }

    @Test func halfOpenTheGapLiesOnTheFold() {
        var stage = WideWindow.all[8].stage
        stage.fold = 475.5
        #expect(stage.foldBand == 455.5...495.5)
        stage.isPushed = true
        #expect(stage.placesWidth == 468 && stage.push == 482)
        #expect(stage.foldBand == nil)
    }

    /// Wherever "My location" is open without a position.
    @Test(arguments: [(false, false), (true, false), (false, true)])
    func theWaysToAPlaceStandOnce(hasPlacesOpen: Bool, isPushed: Bool) {
        var stage = WideStage(size: CGSize(width: 1366, height: 1024), hasPlacesOpen: hasPlacesOpen, isMac: false)
        stage.isPushed = isPushed
        let hasList = hasPlacesOpen || isPushed
        #expect(stage.hasWaysOnPage != (hasList && stage.hasWaysInList(isSearchingHere: true)))
        #expect(stage.hasWaysInList(isSearchingHere: false))
    }

    @Test func theMarkKeepsItsPlaceUnderTheValues() {
        var stage = WideWindow.all[1].stage
        #expect(stage.hasMarkUnderValues(fits: true) && !stage.hasMarkUnderValues(fits: false))
        stage.isPushed = true
        #expect(!stage.hasMarkUnderValues(fits: true))
        #expect(!WideWindow.all[2].stage.hasMarkUnderValues(fits: true))
    }

    /// Pushed aside he is whole in sight, or as far as the words leave him.
    @Test(arguments: [680.0, 744, 834, 980])
    func theFrogMovesBesideTheList(width: CGFloat) {
        var stage = WideStage(size: CGSize(width: width, height: 1000), hasPlacesOpen: false, isMac: false)
        stage.isPushed = true
        let x = stage.frog(at: 500, beside: [])
        #expect(stage.push + x + stage.frogWidth <= width - 20 || x == 10 - 0.22 * stage.frogWidth)
        let words = CGRect(x: 28, y: 100, width: 200, height: stage.rim - 110)
        #expect(stage.frog(at: 500, beside: [words]) + 0.22 * stage.frogWidth >= words.maxX)
    }
}
