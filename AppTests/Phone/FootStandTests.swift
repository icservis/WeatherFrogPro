import CoreGraphics
import Testing

struct FootStandTests {
    /// From the narrowest window of a Mac to the open iPhone Duo.
    static let widths: [CGFloat] = [320, 360, 375, 393, 402, 440, 466, 669]

    @Test(arguments: widths) func thePiecesStandAsFarFromOneSideAsFromTheOther(width: CGFloat) {
        let stand = FootStand(width: width)
        #expect(stand.pair.minX == width - stand.find.maxX)
        #expect(stand.pair.height == stand.find.height && stand.find.width == stand.find.height)
    }

    @Test func onAPhoneTheyStandAtItsSidesAndOnAWiderPageInTheMiddle() {
        for width in Self.widths where width <= 440 {
            #expect(FootStand(width: width).pair.minX == FootStand.margin)
        }
        let open = FootStand(width: 669)
        #expect(open.pair.minX == 134 && open.find.maxX == 535)
    }

    @Test(arguments: widths) func nothingLiesOverAnother(width: CGFloat) {
        let stand = FootStand(width: width)
        #expect(stand.find.minX - stand.pair.maxX >= FootStand.gap)
        for (first, second) in zip(stand.buttons, stand.buttons.dropFirst()) {
            #expect(first.maxX <= second.minX)
        }
    }

    @Test(arguments: widths) func aFingerFindsEach(width: CGFloat) {
        let stand = FootStand(width: width)
        #expect(stand.buttons.count == 3)
        #expect(stand.buttons.allSatisfy { $0.width >= 44 && $0.height >= 44 })
        #expect(stand.buttons.dropLast().allSatisfy(stand.pair.contains))
    }
}
