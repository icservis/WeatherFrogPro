import CoreGraphics
import Testing

struct RoadPullingTests {
    private let phone = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)
    private let small = RoadStage(size: CGSize(width: 375, height: 667), safeTop: 20, safeBottom: 0)

    @Test func aSheetIsPulledOnlyToWhereItIsNot() {
        #expect(phone.ways(open: 0, isAtTop: true) == .up)
        #expect(phone.ways(open: 1, isAtTop: true) == .down)
        #expect(phone.ways(open: 0.4, isAtTop: true) == [.up, .down])
    }

    @Test func whatIsScrolledGoesToItsTopFirst() {
        #expect(small.ways(open: 1, isAtTop: false).isEmpty)
        #expect(small.ways(open: 1, isAtTop: true) == .down)
    }

    @Test func theLineIsCutWithAirUnderIt() {
        #expect(phone.shownLine(open: 0) == 0 && phone.shownLine(open: 1) == 252)
        for stage in [phone, small] {
            for open in stride(from: CGFloat(0), through: 1, by: 0.125) {
                #expect((6...18).contains(stage.room(open: open) - stage.shownLine(open: open)))
            }
        }
    }

    /// With a warning on the usual phones, and without one on a small one, the line gives what is missing.
    @Test(arguments: [(874.0, 288.0, 250.0), (874, 340, 240), (852, 340, 218), (812, 288, 230), (667, 288, 214)])
    func theLineIsLowerBeforeAnythingScrolls(_ height: CGFloat, _ content: CGFloat, _ band: CGFloat) {
        var stage = RoadStage(
            size: CGSize(width: 390, height: height), safeTop: 59, safeBottom: height < 700 ? 0 : 34)
        stage.content = content
        #expect(stage.band == band)
        #expect(stage.scrolls(content, .up) == (height < 700))
        #expect(stage.edge(.up) >= RoadStage.leastMap)
    }

    @Test func onlyWhatIsHigherThanItsRoomScrolls() {
        for open in stride(from: CGFloat(0), through: 1, by: 0.125) {
            #expect(!phone.scrolls(288, RoadOpening(open: open, rest: open)))
        }
        #expect(!small.scrolls(288, .low) && small.scrolls(288, .up))
    }

    @Test func aSheetThatFillsItsRoomAlwaysShowsItsLineAndScrolls() {
        var stage = phone
        stage.content = 900
        #expect(stage.travel == 0 && stage.unfolded(.low) == 1 && stage.hasSmallSigns(.low))
        #expect(stage.ways(open: 0, isAtTop: true).isEmpty)
        #expect(stage.scrolls(900, .low))
        #expect(phone.unfolded(.low) == 0 && phone.unfolded(.up) == 1 && !phone.hasSmallSigns(.low))
        // Beside the road it is never put away either.
        let wide = RoadStage(size: CGSize(width: 600, height: 1100), safeTop: 24, safeBottom: 20)
        #expect(wide.unfolded(.low) == 1 && !wide.scrolls(288, .low) && !wide.hasSmallSigns(.low))
    }

    /// The edge and what lies under the line go apart by as much as the line unfolds, so "Leave" stays where it is.
    @Test func underAFingerTheLineUnfoldsAsFarAsTheEdgeGoes() {
        #expect(small.travel < small.lineRoom)
        for stage in [phone, small] {
            for open in stride(from: CGFloat(0), through: 1, by: 0.125) {
                let up = stage.unfolded(RoadOpening(open: open, rest: 0)) * stage.lineRoom
                #expect(abs(up - (stage.edge(.low) - stage.edge(open: open))) < 0.01)
                let down = (1 - stage.unfolded(RoadOpening(open: open, rest: 1))) * stage.lineRoom
                #expect(abs(down - (stage.edge(open: open) - stage.edge(.up))) < 0.01)
            }
        }
    }
}
