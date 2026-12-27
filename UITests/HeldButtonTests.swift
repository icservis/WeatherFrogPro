import XCTest

/// The buttons that do not grow with the text show themselves large under a finger that stays, and still do what
/// they are there for when it lifts.
@MainActor
final class HeldButtonTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// Pressed twice by one touch it would say Edit again.
    private func pressesOnce(_ look: Look) throws {
        let walk = Walk(look)
        try walk.openPlaces()
        for seconds in [0.05, 0.12, 0.17, 0.2, 0.4, 1] {
            for (now, then) in [(Word.edit, Word.done), (.done, .edit)] {
                try walk.hold(walk.button(now), for: seconds)
                XCTAssert(walk.button(then).waitForExistence(timeout: 5), "\(now) after \(seconds) s")
                try walk.leave(walk.button(now))
            }
        }
    }

    func testPressesOnce() throws { try pressesOnce(.largestText) }
    func testPressesOnceInUsualText() throws { try pressesOnce(.light) }

    func testRoundButtons() throws {
        let walk = Walk(.largestText)
        try walk.hold(walk.button(.places))
        try walk.hold(walk.button(.settings))
        try walk.arrive(walk.words(.settings))
        try walk.scroll(to: walk.button(.about))
        try walk.tap(walk.button(.about))
        try walk.hold(walk.button(.back))
        try walk.leave(walk.button(.back))
        try walk.hold(walk.button(.close))
        try walk.leave(walk.button(.close))
        try walk.arrive(walk.button(.edit))
    }

    /// In a wide window the capsule is another one, so this goes on an iPad, too.
    func testCapsule() throws {
        let walk = Walk(.largestText)
        try walk.hold(walk.button(.chart))
        try walk.hold(walk.button(.close))
        try walk.leave(walk.button(.close))
        try walk.hold(walk.button(.find))
        try walk.arrive(walk.app.keyboards.firstMatch)
    }

    func testMovedAway() throws {
        let walk = Walk(.largestText, ["-samplePlaces", "moods"])
        try walk.openPlaces()
        let gear = walk.button(.settings)
        // The list scrolls, and the gear goes with the finger. Then a finger that stays first.
        for seconds in [0, 0.35] {
            try walk.arrive(gear)
            XCTAssert(gear.isHittable)
            drag(gear, by: -120, after: seconds)
            XCTAssertFalse(walk.button(.close).waitForExistence(timeout: 2), "gear after \(seconds) s")
            walk.app.swipeDown()
        }
        try walk.tap(gear)
        try walk.arrive(walk.button(.close))
        for seconds in [0, 0.35] {
            drag(walk.button(.close), by: 45, after: seconds)
            XCTAssertFalse(walk.button(.close).waitForNonExistence(timeout: 2), "sheet after \(seconds) s")
        }
    }

    func testSwitchedOff() throws {
        let walk = Walk(.largestText, ["-place", "prague", "-sampleFailure", "offline"])
        try walk.arrive(walk.button(.retry))
        XCTAssertFalse(walk.button(.chart).isEnabled)
        try walk.hold(walk.button(.chart), for: 0.5)
        XCTAssertFalse(walk.button(.close).waitForExistence(timeout: 2))
    }

    private func drag(_ element: XCUIElement, by way: CGFloat, after seconds: TimeInterval) {
        let start = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(
            forDuration: seconds, thenDragTo: start.withOffset(CGVector(dx: 0, dy: way)), withVelocity: .default,
            thenHoldForDuration: 0.2)
    }
}
