import CoreGraphics
import Testing

struct HourStopsTests {
    private static let road = HourRoadTests.Window.upright.road()

    @Test(arguments: [(0.0, 0), (5.7, 0), (5.9, 1), (133.7, 12), (825, 71), (900, 71), (-40, 0)])
    func aFingerThatRestedEndsOnTheNearestHour(_ offset: Double, _ hour: Int) {
        #expect(HourStops.rest(Self.road, at: offset, finger: nil) == hour)
    }

    /// Fingers and the hours they let go at, as measured on a phone.
    @Test(arguments: [(11.5, 35), (36.43, 60), (39.53, 63), (30, 54), (56.03, 71)])
    func aQuickFlickRollsNoFurtherThanADay(_ finger: Double, _ hour: Int) {
        #expect(HourStops.rest(Self.road, at: Self.road.range, finger: finger) == hour)
    }

    @Test(arguments: [(43.8, 20), (61.39, 38), (20.2, 0)])
    func norDoesOneBack(_ finger: Double, _ hour: Int) {
        #expect(HourStops.rest(Self.road, at: 0, finger: finger) == hour)
    }

    @Test func aGentleFlickEndsWhereItWould() {
        #expect(HourStops.rest(Self.road, at: Self.road.step * 17.4, finger: 12) == 17)
    }

    @Test func mirroredTheSameHoursCount() {
        let road = HourRoadTests.Window.upright.road(isMirrored: true)
        #expect(HourStops.rest(road, at: 0, finger: 11.5) == 35)
        #expect(HourStops.rest(road, at: road.range, finger: 43.8) == 20)
    }

    /// The page itself may go anywhere: "Now" from the last hour is further than a day.
    @Test func whatNoFingerThrewGoesAllTheWay() {
        #expect(HourStops.rest(Self.road, at: 0, finger: nil) == 0)
        #expect(HourStops.rest(Self.road, at: Self.road.range, finger: nil) == 71)
    }

    @Test func aWishIsTakenOnce() {
        var walk = HourWalk(at: 30)
        walk.goToNow()
        #expect(walk.wish == .roll(to: 0, seconds: 0.6))
        // The hours have not moved yet.
        #expect(walk.hour == 30)
        #expect(walk.takeWish() != nil)
        #expect(walk.takeWish() == nil)
    }

    @Test func anHourThatGetsAnotherPlaceIsReadAtOnce() {
        var walk = HourWalk(at: 30)
        walk.stand(at: 29)
        #expect(walk.hour == 29)
        #expect(walk.wish == .stand(at: 29))
    }

    // MARK: Where they stand

    @Test(arguments: [(0.0, 0), (5.9, 1), (354, 30), (825, 71), (900, 71), (-40, 0)])
    func underWayTheOffsetSaysWhichHourIsRead(_ offset: Double, _ hour: Int) {
        #expect(HourAnswer(Self.road, hour: 12, offset: offset, isAtRest: false) == .read(hour))
    }

    /// Of 11.6 points an hour. Beyond both ends the scroll view comes back by itself.
    @Test(arguments: [
        (-40.0, false), (0, true), (138.8, true), (139.1, false), (139.7, false), (150, true), (825, true), (900, false),
    ])
    func atRestTheHourSaysWhereTheyBelong(_ offset: Double, _ isMoved: Bool) {
        let place = Self.road.offset(of: 12)
        let answer = HourAnswer(Self.road, hour: 12, offset: offset, isAtRest: true)
        #expect(answer == (isMoved ? .putBack(to: place) : nil))
    }

    /// The system moves hours that rest, by any way. They are put back once and then left alone, on every screen.
    @Test(arguments: HourRoadTests.Window.all, [false, true]) func putBackOnceTheyRest(
        _ window: HourRoadTests.Window, isMirrored: Bool
    ) {
        let road = window.road(isMirrored: isMirrored)
        for hour in 0...road.last {
            for moved in stride(from: CGFloat(0), through: road.range, by: 23) {
                guard case .putBack(let place) = HourAnswer(road, hour: hour, offset: moved, isAtRest: true) else {
                    #expect(abs(moved - road.offset(of: hour)) <= 0.5)
                    continue
                }
                #expect(place == road.offset(of: hour))
                for scale in [CGFloat(1), 2, 3] {
                    let offset = min((place * scale).rounded() / scale, road.range)
                    #expect(HourAnswer(road, hour: hour, offset: offset, isAtRest: true) == nil)
                }
            }
        }
    }
}
