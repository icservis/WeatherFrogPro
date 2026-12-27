import Foundation
import Testing
import WeatherFrogKit

struct SceneTests {
    @Test func theFirstMomentSaysNothing() {
        #expect(WaitingScene(.loading(isSlow: false), isQuiet: true) == nil)
        #expect(WaitingScene(.noPlace) == nil)
    }

    /// Only the plain wait is quiet: a failure is there to be read at once.
    @Test(arguments: [true, false])
    func aFailureNeverWaits(isQuiet: Bool) throws {
        let scene = try #require(WaitingScene(.failed(.offline), isQuiet: isQuiet))
        #expect(scene.sign == .asleep && scene.offersRetry)
    }

    @Test func aWaitThatTakesLongOffersAnotherTry() throws {
        let wait = try #require(WaitingScene(.loading(isSlow: false)))
        let long = try #require(WaitingScene(.loading(isSlow: true)))
        #expect(wait.sign == .dots && long.sign == .dots)
        #expect(!wait.offersRetry && long.offersRetry)
        #expect(wait.sentence.key != long.sentence.key)
    }

    @Test func everyCauseHasItsOwnSentence() {
        let errors: [ForecastError] = [.offline, .notPermitted(detail: "1"), .unavailable(detail: "2")]
        #expect(Set(errors.map(\.sentence.key)).count == errors.count)
        // Nobody needs to know that something was called off.
        #expect(ForecastError.cancelled.sentence.key == ForecastError.unavailable(detail: "").sentence.key)
    }

    @Test(arguments: [
        (nil, StartScene.first, StartScene.Way.locate), (.denied, .denied, .openSettings),
        (.switchedOff, .switchedOff, .openSettings), (.restricted, .restricted, .openSettings),
        (.notFound, .lost, .locate),
    ] as [(LocationFailure?, StartScene, StartScene.Way)])
    func whatCameOfTheSearchDecidesTheWayOut(problem: LocationFailure?, scene: StartScene, way: StartScene.Way) {
        #expect(StartScene(isLocating: false, problem: problem) == scene)
        #expect(scene.way == way)
        // A new try hides the last failure.
        #expect(StartScene(isLocating: true, problem: problem) == .looking)
    }

    @Test func everyStateOfTheSearchSaysSomethingElse() {
        #expect(Set(StartScene.allCases.map(\.sentence.key)).count == StartScene.allCases.count)
        #expect(StartScene.looking.way == .wait)
    }

    @Test func theArrivalIsSpokenWithWhatIsKnown() {
        #expect(Spoken.arrival(place: "Oslo", condition: "Rain", temperature: "6 degrees") == "Oslo, 6 degrees, Rain")
        #expect(Spoken.arrival(place: "Oslo", condition: nil, temperature: nil) == "Oslo")
    }
}

@MainActor
struct ArrivalTests {
    private func window(_ sky: PageSky = .off, rim: CGFloat = 568) -> WindowState {
        let window = WindowState()
        window.departure = (UUID(), Departure(sky: sky))
        window.setFrog(UUID(), at: FrogStand(x: 31, rim: rim, width: 340))
        return window
    }

    @Test func aPageBeginsAtTheRimAndTheFrogOfTheOneBefore() throws {
        let arrival = try #require(Arrival(in: window(), place: nil, name: nil))
        let stage = Stage(size: CGSize(width: 402, height: 874), safeTop: 62)
        let begun = arrival.begin(stage, isMirrored: false)
        #expect(abs(begun.rim - 568) < 0.001)
        #expect(begun.frogX == 31 && begun.frogSize.width == 340)
        // The words stay where they are.
        #expect(begun.headerTop == stage.headerTop && begun.pin == stage.pin)
    }

    /// The frog is measured in the window, a page from its own edge.
    @Test func roomBeforeThePageDoesNotMoveTheFrog() throws {
        let arrival = try #require(Arrival(in: window(), place: nil, name: nil))
        let stage = Stage(size: CGSize(width: 402, height: 678), safeTop: 16, sides: PageSides(leading: 20))
        #expect(arrival.begin(stage, isMirrored: false).frogX == 11)
        // The other way the page begins on the right.
        #expect(arrival.begin(stage, isMirrored: true).frogX == 31)
    }

    /// Also from a page that stood lower or higher.
    @Test(arguments: [150.0, 408, 700])
    func theWayMayLeadUpOrDown(rim: CGFloat) throws {
        let window = window(rim: rim)
        let layout = SceneLayout(
            .waiting, sign: .asleep, size: CGSize(width: 402, height: 874), safeTop: 62, header: 134)
        let arrival = try #require(Arrival(in: window, place: nil, name: nil))
        #expect(abs(arrival.begin(layout.stage, isMirrored: false).rim - rim) < 0.001)
    }

    @Test func withoutAPageBeforeThereIsNoWay() {
        let window = window()
        window.departure = nil
        #expect(Arrival(in: window, place: nil, name: nil) == nil)
    }

    /// The words and the sign of a place never stand over another, not even for the first moment.
    @Test func nothingIsSaidOfAnotherPlace() throws {
        let window = window(.weather(.sun)), sign = SignStand(sign: .asleep, room: 200, foot: 54)
        let words = SceneWords(name: "Prague", sentence: "The weather is unavailable right now.")
        window.departure?.look = Departure(sky: .weather(.sun), words: words, sign: sign, place: "prague")

        let same = try #require(Arrival(in: window, place: "prague", name: "Prague"))
        #expect(same.words == words && same.sign == sign)
        let other = try #require(Arrival(in: window, place: "tokyo", name: "Tokyo"))
        #expect(other.words == SceneWords(name: "Tokyo") && other.sign == nil)
        let start = try #require(Arrival(in: window, place: nil, name: nil))
        #expect(start.words?.name == nil && start.words?.sentence == nil && start.sign == nil)
        // The sky is only a colour, and stays.
        #expect(other.from.sky == .weather(.sun))
    }
}
