import QuartzCore
import Testing

/// How the layers go, halt and go on.
@MainActor
@Suite struct SkyMotorTests {
    private final class Clock { var time = 1000.0 }

    private let clock = Clock()
    private let course = SkyCourse()
    private let motor: SkyMotor
    private let size = CGSize(width: 402, height: 534)

    init() {
        motor = SkyMotor(course: course) { [clock] in clock.time }
    }

    private func order(
        _ rest: SkyMotor.Rest, ids: [String] = ["one"], opacity: Double = 1, speed: Double = 100
    ) -> SkyMotor.Order {
        SkyMotor.Order(
            drifts: ids.map { id in
                SkyDrift(
                    id: id, picture: SkyPicture(name: "none") { nil },
                    frame: CGRect(x: 0, y: 0, width: 5000, height: 100), speed: CGVector(dx: speed, dy: 0),
                    opacity: opacity, sway: SkySway(width: 4, period: 6),
                    pulse: SkyPulse(beats: [.init(time: 1, light: 1)], period: 4, still: 0.5))
            },
            rest: rest, quiet: [], calm: 1)
    }

    /// The layer that moves, and the one that shines.
    private func cart(_ index: Int = 0) throws -> CALayer {
        try #require(try shine(index).sublayers?.first)
    }
    private func shine(_ index: Int = 0) throws -> CALayer {
        try #require(motor.root.sublayers?[index].sublayers?.first)
    }

    @Test func goesHaltsWhereItIsAndGoesOnFromThere() throws {
        motor.show(order(.moving), in: size)
        #expect(Set(try cart().animationKeys() ?? []) == ["across", "sway"])
        #expect(try shine().animationKeys() == ["pulse"])
        #expect(try #require(cart().animation(forKey: "across")).duration == 50)

        clock.time += 53
        motor.show(order(.held), in: size)
        // Once round and three seconds more.
        #expect(try abs(cart().position.x - 300) < 0.01)
        // Nothing is left that could cost.
        #expect(try cart().animationKeys() == nil)
        #expect(try shine().animationKeys() == nil)
        #expect(try shine().opacity == 0.5)

        // However long it stood.
        clock.time += 500
        motor.show(order(.moving), in: size)
        let across = try #require(cart().animation(forKey: "across"))
        #expect(abs(across.timeOffset - 3) < 0.001)
        #expect(abs(across.beginTime - 1553) < 0.001)
    }

    @Test func standsAsItWasComposed() throws {
        motor.show(order(.moving), in: size)
        clock.time += 7
        motor.show(order(.composed), in: size)
        #expect(try cart().position == .zero)
        #expect(try cart().animationKeys() == nil)
    }

    @Test func aLayerWithAnotherOpacityIsTheSameLayer() throws {
        motor.show(order(.moving), in: size)
        let cart = try cart()
        motor.show(order(.moving, opacity: 0.4), in: size)
        #expect(try self.cart() === cart)
        #expect(motor.root.sublayers?.count == 1)
    }

    /// The old one goes while the new one comes.
    @Test func anotherSpeedIsAnotherLayer() throws {
        motor.show(order(.moving), in: size)
        clock.time += 5
        motor.show(order(.moving, speed: -30), in: size)
        #expect(motor.root.sublayers?.count == 2)
    }

    /// While a page finds its measures nobody has seen it yet.
    @Test func inItsFirstMomentALayerIsPutElsewhere() throws {
        motor.show(order(.moving), in: size)
        clock.time += 0.2
        motor.show(order(.moving, speed: -30), in: size)
        #expect(motor.root.sublayers?.count == 1)
        #expect(try #require(cart().animation(forKey: "across")).duration == 5000 / 30)
    }

    // MARK: From one page to the next

    private func next() -> SkyMotor { SkyMotor(course: course) { [clock] in clock.time } }

    private func way(of motor: SkyMotor) throws -> CGFloat {
        try #require(motor.root.sublayers?.first?.sublayers?.first?.sublayers?.first).position.x
    }

    @Test func theNextSkyGoesOnFromThere() throws {
        motor.show(order(.moving), in: size)
        clock.time += 12
        // Held over it while it goes, as the page before it stands on the next one.
        let held = next()
        held.show(order(.held), in: size)
        #expect(try abs(way(of: held) - 1200) < 0.01)
        clock.time += 1
        // That it stands says nothing of the one that moves.
        let new = next()
        new.show(order(.held), in: size)
        #expect(try abs(way(of: new) - 1300) < 0.01)
    }

    @Test func aPageThatWasCoveredWaitsForTheNext() throws {
        motor.show(order(.moving), in: size)
        clock.time += 12
        motor.show(order(.held), in: size)
        clock.time += 300
        let new = next()
        new.show(order(.held), in: size)
        #expect(try abs(way(of: new) - 1200) < 0.01)
    }

    /// With Reduce Motion every page stands as it was composed.
    @Test func whatIsComposedStandsAtTheBeginning() throws {
        motor.show(order(.moving), in: size)
        clock.time += 12
        let new = next()
        new.show(order(.composed), in: size)
        #expect(try way(of: new) == 0)
    }

    @Test func theFirstLiesAtTheBack() throws {
        motor.show(order(.held, ids: ["far", "near"]), in: size)
        #expect(motor.root.sublayers?.map(\.zPosition) == [0, 1])
    }
}

/// A window that is drawn larger: its layers take their new places, and none fades.
@MainActor
@Suite struct SkyMotorSizeTests {
    private let motor = SkyMotor { 1000 }

    private func show(_ x: CGFloat, _ width: CGFloat, quiet: [CGRect] = [], gone: [CGRect] = []) {
        let drift = SkyDrift(
            id: "one", picture: SkyPicture(name: "none") { nil }, frame: CGRect(x: x, y: 0, width: 200, height: 100),
            period: CGSize(width: 3600, height: 0), speed: CGVector(dx: 5, dy: 0))
        motor.show(
            SkyMotor.Order(drifts: [drift], rest: .held, quiet: quiet, calm: 0.5, gone: gone),
            in: CGSize(width: width, height: 400))
    }

    @Test func aLayerMovesWithTheWindow() throws {
        show(300, 900)
        let layer = try #require(motor.root.sublayers?.first)
        for width in stride(from: 901.0, through: 960, by: 1) { show(300 + (width - 900) / 2, width) }
        #expect(motor.root.sublayers?.count == 1)
        #expect(motor.root.sublayers?.first === layer)
    }

    @Test func aPlaceBeyondTheWindowIsNoPlace() {
        show(300, 900, quiet: [CGRect(x: 2000, y: -500, width: 80, height: 40)], gone: [
            CGRect(x: -900, y: 900, width: 300, height: 9000), CGRect(x: 0, y: 200, width: 300, height: 9000),
        ])
        #expect(motor.root.mask != nil)
    }
}
