import CoreGraphics
import Testing

struct PullWaysTests {
    @Test(arguments: [
        (CGPoint(x: 0, y: 100), true, false), (CGPoint(x: 90, y: 100), true, false),
        (CGPoint(x: 0, y: -100), false, true), (CGPoint(x: -90, y: -100), false, true),
        // Sideways, exactly between both, and at rest.
        (CGPoint(x: 110, y: 100), false, false), (CGPoint(x: 100, y: -100), false, false), (.zero, false, false),
    ])
    func aPullBeginsOnlyOnItsWay(_ speed: CGPoint, down: Bool, up: Bool) {
        #expect(PullWays.down.begins(speed) == down)
        #expect(PullWays.up.begins(speed) == up)
        #expect(PullWays([.down, .up]).begins(speed) == (down || up))
        #expect(!PullWays().begins(speed))
    }

    @Test func aFingerThatTurnsBackDoesNotPullTheOtherWay() {
        #expect(PullWays.down.held(40) == 40 && PullWays.down.held(-40) == 0)
        #expect(PullWays.up.held(-40) == -40 && PullWays.up.held(40) == 0)
        #expect(PullWays([.down, .up]).held(40) == 40 && PullWays([.down, .up]).held(-40) == -40)
    }
}
