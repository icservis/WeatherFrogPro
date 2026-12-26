import CoreGraphics
import Testing

struct TodayStageTests {
    private let stage = Stage(size: CGSize(width: 402, height: 874), safeTop: 62)

    private func row(_ y: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: 0, y: y, width: 402, height: height)
    }

    @Test func whatFitsUnderThePinnedRimStopsThere() {
        #expect(stage.offset(showing: row(stage.rim, 250)) == stage.travel)
    }

    @Test func whatEndsBehindTheButtonsStandsJustOverThem() {
        let offset = stage.offset(showing: row(1000, 300))
        #expect(1300 - offset == stage.freeFoot)
    }

    @Test(arguments: [700.0, 5000])
    func whatIsLongerThanThePageShowsItsBeginning(height: CGFloat) {
        let offset = stage.offset(showing: row(1000, height))
        #expect(1000 - offset == stage.pin + 34)
    }

    @Test func aPageThatShowsItAllStaysWhereItIs() {
        #expect(stage.offset(revealing: row(1000, 300), scrolled: 700) == nil)
    }

    @Test func aPageNeverGoesBackToRevealSomething() {
        // Its beginning is over the pinned rim already.
        #expect(stage.offset(revealing: row(1000, 2000), scrolled: 900) == nil)
    }

    @Test func aDayOpenedAtRestPinsTheRim() {
        #expect(stage.offset(revealing: row(700, 200), scrolled: 0) == stage.travel)
    }
}
