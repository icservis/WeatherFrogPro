import Foundation
import WeatherFrogKit

/// What the page of a wide window tells while there is no weather. A phone has a page for the start and one for a
/// place that waits; here one page tells both.
struct PageScene: Sendable {
    /// What can be done, on the sheet.
    enum Way: Sendable, Hashable {
        case none, retry
        case find(StartScene.Way)
    }

    /// Said on the sky. Nothing in the first moment of a place.
    let sentence: LocalizedStringResource?
    let sign: SceneSign?
    let way: Way
    let sky: PageSky

    /// The start, and "My location" without a position.
    init(_ start: StartScene) {
        (sentence, sign, way, sky) = (start.sentence, .question, .find(start.way), .weather(.sun))
    }

    /// - Parameters:
    ///   - isQuiet: the first moment, in which an answer from the store may still come.
    ///   - before: what stood over the page until then, and stays for that moment.
    init(_ state: WeatherModel.State, isQuiet: Bool, before: PageSky?) {
        let scene = WaitingScene(state, isQuiet: isQuiet)
        sentence = scene?.sentence
        sign = scene?.sign
        way = scene?.offersRetry == true ? .retry : .none
        sky = scene == nil ? before ?? .off : .off
    }

    /// Nothing is said yet, and what stood on the page before keeps its place.
    var isQuiet: Bool { sign == nil }

    /// Changes when something else is told. `nil` while nothing is.
    var turn: Turn? { sentence.map { Turn(sentence: $0.key, sign: sign) } }

    struct Turn: Sendable, Hashable {
        let sentence: String
        let sign: SceneSign?
    }
}
