import CoreGraphics
import Testing

struct HourRoadTests {
    /// The measures of the drawing, from the smallest phone to the largest, upright and on its side.
    struct Window: Sendable, CustomTestStringConvertible {
        let width, first, hourWidth, after: CGFloat
        let content, step: CGFloat

        var testDescription: String { "\(Int(width)) wide" }
        func road(last: Int = 71, isMirrored: Bool = false) -> HourRoad {
            HourRoad(
                first: first, hourWidth: hourWidth, after: after, window: width, last: last, isMirrored: isMirrored)
        }

        static let upright = Window(
            width: 402, first: 172.72, hourWidth: 402 / 28.7, after: 60, content: 1227, step: 11.6)
        static let all = [
            upright,
            Window(width: 440, first: 186.4, hourWidth: 440 / 28.7, after: 60, content: 1335, step: 12.6),
            Window(width: 375, first: 163, hourWidth: 375 / 28.7, after: 60, content: 1151, step: 10.9),
            Window(width: 320, first: 143.2, hourWidth: 12, after: 60, content: 1055, step: 10.4),
            Window(width: 874, first: 264, hourWidth: 874 / 48.5, after: 75, content: 1618, step: 10.5),
            Window(width: 956, first: 264, hourWidth: 956 / 48.5, after: 75, content: 1738, step: 11),
            Window(width: 667, first: 222, hourWidth: 14, after: 33, content: 1249, step: 8.2),
        ]
    }

    @Test(arguments: Window.all) func theMeasuresAreThoseOfTheDrawing(_ window: Window) {
        let road = window.road()
        #expect(abs(road.content - window.content) <= 1)
        #expect(abs(road.step - window.step) < 0.06)
    }

    @Test(arguments: Window.all, [false, true]) func everyHourHasItsOffsetAndItsPlace(
        _ window: Window, isMirrored: Bool
    ) {
        let road = window.road(isMirrored: isMirrored)
        for hour in 0...road.last {
            let offset = road.offset(of: hour)
            #expect(offset >= 0 && offset <= road.range)
            #expect(Int(road.hour(at: offset).rounded()) == hour)
            #expect(road.hour(under: road.x(of: CGFloat(hour))) == hour)
            // The line of the reading is always on the screen.
            let line = road.x(of: CGFloat(hour)) - offset
            #expect(line > 0 && line < road.window)
        }
    }

    @Test func beyondBothEndsTheFirstAndTheLastHourAreRead() {
        let road = Window.upright.road()
        #expect(road.hour(at: -120) == 0)
        #expect(road.hour(at: road.range + 120) == 71)
        #expect(road.hour(under: 3) == 0)
        #expect(road.hour(under: road.content) == 71)
        #expect(road.offset(of: 90) == road.range)
        #expect(road.offset(of: -4) == 0)
    }

    @Test func mirroredTheFirstHourStandsAtTheRight() {
        let road = Window.upright.road(isMirrored: true)
        #expect(road.offset(of: 0) == road.range)
        #expect(road.offset(of: 71) == 0)
        #expect(road.x(of: 0) == road.content - road.first)
    }

    @Test(arguments: [1, 6, 11, 23, 47, 70]) func fewerHoursCanAllBeReadToo(_ last: Int) {
        for window in Window.all {
            let road = window.road(last: last)
            #expect(road.step >= HourRoad.leastStep - 0.001)
            #expect(road.hour(at: road.range) == CGFloat(last))
            #expect(road.content >= road.x(of: CGFloat(last)) + window.after - 1)
            let line = road.x(of: CGFloat(last)) - road.range
            #expect(line > 0 && line < road.window)
        }
    }

    @Test(arguments: [0, -1]) func oneHourAloneDoesNotMove(_ last: Int) {
        let road = Window.upright.road(last: last)
        #expect(road.last == 0)
        #expect(road.range == 0)
        #expect(road.hour(at: 30) == 0)
        #expect(road.hour(under: 300) == 0)
        #expect(road.offset(of: 5) == 0)
        #expect(road.seen(from: 160, to: 200) == 0...0)
        #expect(road.seen(from: 380, to: 420) == nil)
    }

    @Test func aPageWithoutSizeIsNoTrouble() {
        let road = HourRoad(first: 0, hourWidth: 0, after: 0, window: 0, last: 71)
        #expect(road.hour(under: 10) == 0)
        #expect(road.hour(at: 0) == 0)
    }

    @Test func theDotStandsOnTheHourItselfAtRest() {
        let road = Window.upright.road()
        // A scroll view rests on whole pixels.
        for hour in 0...71 {
            #expect(road.place(at: (road.offset(of: hour) * 3).rounded() / 3) == CGFloat(hour))
        }
        #expect(road.place(at: road.step * 10.5) == 10.5)
    }

    @Test(arguments: [false, true]) func aWordIsWholeOrNotThereAtRest(_ isMirrored: Bool) throws {
        let road = Window.upright.road(isMirrored: isMirrored)
        for left in stride(from: CGFloat(10), to: road.content - 60, by: 37) {
            let right = left + 48
            let seen = try #require(road.seen(from: left, to: right))
            for hour in 0...road.last {
                let offset = road.offset(of: hour)
                let isWhole = left - offset >= 4.98 && right - offset <= road.window - 4.98
                #expect(seen.contains(hour) == isWhole)
                #expect(road.share(of: seen, at: offset) == (isWhole ? 1 : 0))
            }
        }
        #expect(road.seen(from: 100, to: 600) == nil)
    }

    @Test func aWordFadesBetweenTwoHours() {
        let road = Window.upright.road()
        #expect(abs(road.share(of: 10...20, at: road.step * 9.5) - 0.5) < 0.001)
        #expect(abs(road.share(of: 10...20, at: road.step * 20.5) - 0.5) < 0.001)
    }

    /// A finger pulls the hours beyond both ends. What is whole there stays, what would be cut goes.
    @Test(arguments: Window.all, [false, true]) func pulledBeyondTheEndsNoWordIsCut(
        _ window: Window, isMirrored: Bool
    ) throws {
        let road = window.road(isMirrored: isMirrored)
        for left in stride(from: CGFloat(10), to: road.content - 60, by: 7) {
            let right = left + 48
            guard let seen = road.seen(from: left, to: right, leading: 60) else { continue }
            for pull in stride(from: CGFloat(0), through: 200, by: 4) {
                for offset in [-pull, road.range + pull] {
                    let share = road.share(of: seen, at: offset)
                    // Less than an hour's way while it fades.
                    let isCut = left - offset < 60 - road.step || right - offset > road.window - 5 + road.step
                    let isWhole = left - offset >= 60 + road.step && right - offset <= road.window - 5 - road.step
                    if isCut { #expect(share == 0, "\(left) pulled \(pull)") }
                    if isWhole { #expect(share == 1, "\(left) pulled \(pull)") }
                }
            }
        }
    }

    /// The names of the days stand still in the window however far the hours are pulled.
    @Test func whatStandsStillStaysWhenPulled() {
        let road = Window.upright.road()
        #expect(road.share(of: 60...71, atHour: road.hour(at: road.range + 90)) == 1)
        #expect(road.share(of: 0...12, atHour: road.hour(at: -90)) == 1)
    }
}
