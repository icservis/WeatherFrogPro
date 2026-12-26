import CoreGraphics
import Testing

struct WideNumberTests {
    private static let ranges = WideNumber.RangeSizes(
        large: CGSize(width: 62.6, height: 68), small: CGSize(width: 54.5, height: 52))
    /// With a minus: "−14°".
    private static let frostRanges = WideNumber.RangeSizes(
        large: CGSize(width: 80, height: 68), small: CGSize(width: 69, height: 52))
    private static let sizes: [(CGFloat, CGFloat, Bool)] = [
        (1194, 834, false), (834, 1194, false), (744, 1133, false), (1133, 744, false), (1024, 768, false),
        (768, 1024, false), (1366, 1024, false), (1024, 1366, false), (980, 760, true), (1440, 900, true),
        (1000, 760, true), (800, 760, true), (680, 760, true), (680, 1300, false),
    ]

    private func stage(_ size: (CGFloat, CGFloat, Bool)) -> WideStage {
        WideStage(
            size: CGSize(width: size.0, height: size.1), hasPlacesOpen: size.0 >= 1000, isMac: size.2)
    }

    @Test(arguments: WideWindow.all)
    func theNumberStandsWhereItIsDrawn(_ window: WideWindow) {
        let stage = window.stage
        let number = WideNumber("21°", on: stage, ranges: Self.ranges, words: [])
        #expect(abs(stage.origin + number.origin.x - window.number.minX) < 1.5)
        #expect(abs(number.origin.y - window.number.minY) < 1.5)
        #expect(abs(number.figure.width - window.number.width) < 1.5)
        #expect(abs(number.figure.height - window.number.height) < 1.5)
        #expect(number.isRangeSmall == (window.range.height == 52))
        #expect(abs(stage.origin + number.range.x - window.range.minX) < 1.5)
        #expect(abs(number.range.y - window.range.minY) < 1.5)
        #expect(abs(stage.origin + number.frogX - window.frogX) < 1.5)
    }

    @Test(arguments: sizes.indices)
    func usualTemperaturesShareOneHeight(_ index: Int) throws {
        let stage = stage(Self.sizes[index])
        let heights = (0...39).map {
            WideNumber("\($0)°", on: stage, ranges: Self.ranges, words: []).figure.height
        }
        let (low, high) = (try #require(heights.min()), try #require(heights.max()))
        #expect(high <= low * 1.025 + 1)
        let frost = [-10, -14, -28, -40].map {
            WideNumber("\u{2212}\(-$0)°", on: stage, ranges: Self.frostRanges, words: [], isFrost: true).figure.height
        }
        #expect(try #require(frost.min()) >= 0.68 * high)
    }

    @Test(arguments: sizes.indices, [false, true])
    func everythingStaysOnThePageAndOffTheWords(_ index: Int, isMirrored: Bool) {
        let stage = stage(Self.sizes[index])
        let words = CGRect(x: stage.margin, y: stage.wordsTop, width: stage.wordsWidth, height: 120)
        for text in ["0°", "4°", "21°", "39°", "104°", "\u{2212}4°", "\u{2212}28°"] {
            let ranges = text.hasPrefix("\u{2212}") ? Self.frostRanges : Self.ranges
            let number = WideNumber(text, on: stage, ranges: ranges, words: [words], isMirrored: isMirrored)
            let size = number.isRangeSmall ? ranges.small : ranges.large
            #expect(number.range.x + size.width <= stage.page - 14, "\(text)")
            #expect(number.origin.x + number.figure.width <= stage.page, "\(text)")
            let frame = CGRect(
                origin: number.origin, size: CGSize(width: number.figure.width, height: number.figure.height))
            #expect(!frame.intersects(words.insetBy(dx: 1, dy: 1)), "\(text)")
            #expect(number.frogX >= stage.frogEdge, "\(text)")
            #expect(number.frogX + stage.frogWidth <= stage.page - stage.frogEdge + 0.01, "\(text)")
        }
    }

    @Test func halfOpenTheNumberBeginsBehindTheFold() {
        var stage = WideWindow.all[8].stage
        stage.fold = 475.5
        let number = WideNumber("21°", on: stage, ranges: Self.ranges, words: [])
        #expect(number.origin.x >= 495 && number.frogX >= 495)
    }

    @Test func withoutATemperatureThereIsStillAPlaceForTheFrog() {
        let stage = WideWindow.all[0].stage
        let number = WideNumber(nil, on: stage, ranges: nil, words: [])
        #expect(number.frogX > stage.page / 3 && number.frogX + stage.frogWidth <= stage.page - 44)
    }
}
