import CoreGraphics
import Testing
import WeatherFrogKit

@MainActor
struct WideHoldTests {
    private let quiet = PageScene(.loading(isSlow: false), isQuiet: true, before: nil)
    private let failed = PageScene(.failed(.offline), isQuiet: true, before: nil)

    @Test func aPlaceKeepsQuietForAMoment() async {
        let hold = WideHold()
        #expect(hold.isQuiet(for: "prague") && hold.isQuiet(for: nil))
        await hold.follow("prague", hasWeather: false, first: .zero)
        #expect(!hold.isQuiet(for: "prague"))
        // Another one begins with its own.
        #expect(hold.isQuiet(for: "oslo"))
    }

    /// Where a forecast runs out later there is a moment again, a shorter one.
    @Test func afterWeatherItBeginsAnew() async {
        let hold = WideHold()
        await hold.follow("prague", hasWeather: false, first: .zero)
        await hold.follow("prague", hasWeather: true)
        #expect(hold.isQuiet(for: "prague"))
        await hold.follow("prague", hasWeather: false, first: .seconds(60), again: .zero)
        #expect(!hold.isQuiet(for: "prague"))
    }

    /// Only weather that comes to a place whose weather stands there is newer. The first of another one is not.
    @Test func itKnowsWhoseWeatherIsShown() async {
        let hold = WideHold()
        #expect(!hold.isShowing("prague") && !hold.isShowing(nil))
        await hold.follow("prague", hasWeather: false, first: .zero)
        #expect(!hold.isShowing("prague"))
        await hold.follow("prague", hasWeather: true)
        #expect(hold.isShowing("prague") && !hold.isShowing("oslo"))
        await hold.follow("oslo", hasWeather: true)
        #expect(hold.isShowing("oslo") && !hold.isShowing("prague"))
        // Where the forecast has run out, new weather takes the place of a sign.
        await hold.follow("oslo", hasWeather: false, again: .zero)
        #expect(!hold.isShowing("oslo"))
    }

    /// The sky of the place before may still be going when the next one is there, and must not come back for it.
    @Test func eachSkyAfterNoneIsAnother() {
        let hold = WideHold()
        #expect(hold.sky(isThere: false) == 0)
        // Newer weather changes the same one.
        #expect([true, true].map(hold.sky) == [1, 1])
        #expect(hold.sky(isThere: false) == 1)
        #expect(hold.sky(isThere: true) == 2)
    }

    /// The person went on to another place.
    @Test func aMomentThatIsLeftEndsNothing() async {
        let hold = WideHold()
        let task = Task { await hold.follow("prague", hasWeather: false, first: .seconds(60)) }
        task.cancel()
        await task.value
        #expect(hold.isQuiet(for: "prague"))
    }

    /// Only then the rim goes with the words that are measured. Later, as when the window gets another size, it is
    /// there at once.
    @Test func thePageIsOnItsWayForAMomentAfterEachTurn() {
        let hold = WideHold()
        let first = ContinuousClock.now
        #expect(!hold.isTurning(at: first))
        hold.turn(at: first)
        #expect(hold.isTurning(at: first) && hold.isTurning(at: first + .milliseconds(559)))
        #expect(!hold.isTurning(at: first + .milliseconds(560)))
        // The next one begins anew, also before the first is over.
        hold.turn(at: first + .milliseconds(300))
        #expect(hold.isTurning(at: first + .milliseconds(800)))
        #expect(!hold.isTurning(at: first + .milliseconds(860)))
    }

    @Test(arguments: WideWindow.all)
    func rimAndFrogStayUntilSomethingIsTold(window: WideWindow) {
        let hold = WideHold()
        var warned = window.stage
        warned.warnings = 67
        warned.wordsFoot = 190
        warned.hasSnow = true
        #expect(hold.stage(window.stage, in: quiet) == window.stage)
        hold.rest = WideHold.Rest(stage: warned, frogX: 123, sky: .weather(.frost))
        let number = WideNumber(nil, on: window.stage, ranges: nil, words: [])
        #expect(hold.stage(window.stage, in: quiet) == warned)
        #expect(hold.number(number, in: quiet).frogX == 123)
        for scene in [failed, nil] {
            #expect(hold.stage(window.stage, in: scene) == window.stage)
            #expect(hold.number(number, in: scene) == number)
        }
    }
}
