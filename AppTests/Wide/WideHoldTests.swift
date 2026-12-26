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

    /// The person went on to another place.
    @Test func aMomentThatIsLeftEndsNothing() async {
        let hold = WideHold()
        let task = Task { await hold.follow("prague", hasWeather: false, first: .seconds(60)) }
        task.cancel()
        await task.value
        #expect(hold.isQuiet(for: "prague"))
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
