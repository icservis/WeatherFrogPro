import Foundation
import WeatherFrogKit

/// Why there is no road, and what can be done about it.
struct RoadProblem: Equatable {
    enum Way: Equatable {
        case again
        /// The app may not look for the person. Only the settings can change that, or a town as the start.
        case settings(LocationWay)
    }

    let sentence: LocalizedStringResource
    let way: Way
    /// Another start would help.
    let needsTown: Bool

    /// - Returns: `nil` while nothing has failed.
    init?(_ search: RoadSearch) {
        switch search {
        case .resting, .locating, .finding: return nil
        case .noLocation(let failure):
            let location = LocationWay(isLocating: false, problem: failure, hasHere: false)
            sentence = location.sentence ?? "Your location could not be found."
            way = location.button == .settings ? .settings(location) : .again
            needsTown = true
        case .failed(let error):
            sentence = switch error {
            case .noRoad: "No road leads there."
            case .offline: "The map service can't be reached. Check your internet connection."
            case .tooMany: "Too many roads at once. Try again in a minute."
            case .cancelled, .unavailable: "The road could not be found."
            }
            (way, needsTown) = (.again, false)
        }
    }
}
