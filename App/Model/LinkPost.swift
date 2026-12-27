import Observation
import WeatherFrogKit

/// Keeps what was tapped outside of any window until the one in front follows it. After a cold start there is no
/// window yet.
@MainActor @Observable
final class LinkPost {
    private(set) var link: PlaceLink?

    /// The last one counts.
    func receive(_ link: PlaceLink) { self.link = link }

    /// Only one window follows it.
    func take() -> PlaceLink? {
        defer { link = nil }
        return link
    }
}

/// The page of the warnings that a link asked for. It opens by itself, but not over what a person has opened since.
struct WarningsWish: Sendable, Hashable {
    enum Step: Sendable, Hashable {
        /// Until there is weather, or until the page stands still.
        case waits
        /// The forecast may be older than the one of the tapped widget.
        case asks(Place.ID)
        case opens
        case ends
    }

    let place: Place.ID
    /// An answer has come since, or the last one is still valid.
    var hasAsked = false

    /// - Parameters:
    ///   - shown: the place of the window.
    ///   - hasPage: a wide window has them on Today. Asked only with weather: before, its size may not be known.
    ///   - hasWarnings: `nil` without weather.
    ///   - isMoving: a page or a sheet is on its way, and has the frog.
    ///   - isCovered: something lies over Today.
    func step(shown: Place.ID?, hasPage: Bool, hasWarnings: Bool?, isMoving: Bool, isCovered: Bool) -> Step {
        guard shown == place, !isCovered else { return .ends }
        guard let hasWarnings else { return .waits }
        guard hasPage else { return .ends }
        guard hasWarnings else { return hasAsked ? .ends : .asks(place) }
        return isMoving ? .waits : .opens
    }
}
