import Foundation
import Testing
import WeatherFrogKit

struct PageSceneTests {
    private static let errors: [ForecastError] = [.offline, .notPermitted(detail: "1"), .unavailable(detail: "2")]

    /// The start and all that comes of the search for the device has the sun over it, as on a phone.
    @Test(arguments: StartScene.allCases)
    func theStartIsBlue(start: StartScene) {
        let scene = PageScene(start)
        #expect(scene.sky == .weather(.sun) && scene.sign == .question)
        #expect(scene.way == .find(start.way) && scene.sentence?.key == start.sentence.key)
        #expect(!scene.isQuiet)
    }

    @Test func theFirstMomentKeepsWhatWasThere() {
        let rain = PageSky.weather(.rain)
        let quiet = PageScene(.loading(isSlow: false), isQuiet: true, before: rain)
        #expect(quiet.isQuiet && quiet.sky == rain && quiet.sentence == nil && quiet.way == .none)
        #expect(quiet.turn == nil)
        #expect(PageScene(.loading(isSlow: false), isQuiet: true, before: nil).sky == .off)
    }

    @Test func aWaitAndEveryFailureHaveTheDusk() {
        let wait = PageScene(.loading(isSlow: false), isQuiet: false, before: .weather(.sun))
        #expect(wait.sky == .off && wait.sign == .dots && wait.way == .none)
        #expect(PageScene(.loading(isSlow: true), isQuiet: true, before: nil).way == .retry)
        for error in Self.errors {
            let scene = PageScene(.failed(error), isQuiet: true, before: .weather(.sun))
            #expect(scene.sky == .off && scene.sign == .asleep && scene.way == .retry && !scene.isQuiet)
        }
    }

    /// From each to the next the page goes over with one movement.
    @Test func eachTellsSomethingElse() {
        let scenes = StartScene.allCases.map(PageScene.init)
            + [false, true].map { PageScene(.loading(isSlow: $0), isQuiet: false, before: nil) }
            + Self.errors.map { PageScene(.failed($0), isQuiet: false, before: nil) }
        #expect(Set(scenes.map(\.turn)).count == scenes.count)
    }
}
