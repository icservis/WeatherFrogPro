import CoreGraphics
import Testing

struct SheetMotionTests {
    private static let phone = CGSize(width: 402, height: 874)
    private let atRest = FrogStand(x: 62, rim: 392, width: 320)

    /// The heights drawn, and what is left of them in a low window.
    @Test(arguments: [(874.0, 150.0, 150.0), (874, 344, 344), (874, 196, 196), (667, 344, 266.8), (480, 150, 150)])
    func theEdgeStandsWhereItIsDrawnUnlessTheWindowIsLow(height: CGFloat, asked: CGFloat, rim: CGFloat) {
        let motion = SheetMotion(size: CGSize(width: 402, height: height), rim: asked)
        #expect(abs(motion.rim - rim) < 0.01)
        #expect(motion.top(1) == motion.rim)
        #expect(motion.top(0) > height)
    }

    @Test func aFrogJustOverTheSheetLiftsItsEdge() {
        let pinned = FrogStand(x: 160, rim: 130, width: 230)
        let motion = SheetMotion(size: Self.phone, page: pinned)
        #expect(motion.rim == 130)
        #expect(motion.hasFrog)
    }

    @Test func aFrogFarOverALowSheetStaysOnHisPage() {
        let pinned = FrogStand(x: 160, rim: 151, width: 230)
        #expect(!SheetMotion(size: Self.phone, rim: 344, page: pinned).hasFrog)
        #expect(SheetMotion(size: Self.phone, rim: 344, page: atRest).hasFrog)
        #expect(SheetMotion(size: Self.phone, rim: 344).hasFrog)
    }

    @Test func heWaitsUntilTheSheetPicksHimUp() {
        let motion = SheetMotion(size: Self.phone, page: atRest)
        #expect(motion.frog(0) == atRest)
        #expect(!motion.hasShadow(0))
        for rise in stride(from: CGFloat(0), through: 1, by: 0.05) {
            let frog = motion.frog(rise)
            // On the page's edge or on the sheet's, never between them.
            #expect(frog.rim == min(atRest.rim, motion.top(rise)))
        }
        #expect(motion.frog(1) == FrogStand(x: 160, rim: 150, width: 230))
        #expect(motion.hasShadow(1))
    }

    /// He is measured from the left side of the window, a page from where it begins: in a language that runs
    /// the other way from the right, with the room beside it on the left or on the right.
    @Test(arguments: [
        (PageSides(), false, 62.0), (PageSides(leading: 84), false, -22), (PageSides(trailing: 84), false, 62),
        (PageSides(), true, 20), (PageSides(leading: 84), true, 20), (PageSides(trailing: 84), true, 104)
    ])
    func aPageCountsHimFromWhereItBegins(sides: PageSides, isMirrored: Bool, x: CGFloat) {
        let stand = atRest.onPage(402, beside: sides, isMirrored: isMirrored)
        #expect(stand == FrogStand(x: x, rim: 392, width: 320))
    }

    @Test func withoutAFrogBelowHeComesWithTheSheet() {
        let motion = SheetMotion(size: Self.phone)
        #expect(motion.frog(0.3) == FrogStand(x: 160, rim: motion.top(0.3), width: 230))
    }

    @Test func aPulledSheetTakesHimDownAgainAndLetsTheLightIn() {
        let motion = SheetMotion(size: Self.phone, page: atRest)
        #expect(motion.top(1, pulled: 100) == 250)
        #expect(motion.frog(1, pulled: 100).rim == 250)
        #expect(motion.frog(1, pulled: 400) == atRest)
        #expect(motion.shade(1) == 1)
        #expect(motion.shade(1, pulled: 100) < 1)
        #expect(motion.shade(1, pulled: 5000) == 0)
    }

    /// Counted from the edge of the sheet, wherever that stands in the window.
    @Test(arguments: [150.0, 344])
    func onlyTheHeadOfAScrolledSheetIsPulled(rim: CGFloat) {
        let motion = SheetMotion(size: Self.phone, rim: rim)
        #expect(motion.canPull(from: rim + 1, depth: 90))
        #expect(motion.canPull(from: rim + 90, depth: 90))
        #expect(!motion.canPull(from: rim + 91, depth: 90))
        #expect(motion.canPull(from: 870, depth: .infinity))
    }

    @Test(arguments: [
        (40.0, 0.0, false), (200, 0, false), (300, 0, true),
        // Quickly down closes it, quickly up again does not.
        (40, 1500, true), (300, -400, false),
        (0, 0, false),
    ])
    func aSheetClosesWhenItWasPulledFarOrFast(pulled: CGFloat, speed: CGFloat, closes: Bool) {
        #expect(SheetMotion(size: Self.phone).closes(pulled: pulled, speed: speed) == closes)
    }
}
