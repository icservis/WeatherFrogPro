import Foundation
import WeatherFrogKit

/// What the fingers on the page lead to. Kept out of every value that is compared.
@MainActor
struct RoadActions {
    /// Reads another stop.
    var read: (RoadStop.ID) -> Void = { _ in }
    /// Leaves at another time.
    var leave: (Date) -> Void = { _ in }
    /// Chooses an end. With both of them the road is looked for.
    var choose: (RoadEnd, RoadPageState.End) -> Void = { _, _ in }
    /// Looks for the road once more, after a failure.
    var findAgain: () -> Void = {}
    /// Asks once more for the weather of the stops that have none.
    var askAgain: () -> Void = {}
    /// Gives up the ends that were chosen, and whatever is under way, for the drive that is there.
    var goBack: () -> Void = {}
    /// Leaves the page.
    var close: () -> Void = {}
    /// Asks where the person is. Only here may the system put its question.
    var askForLocation: () -> Void = {}
    /// Brings the two fields with `.start`, or the road with `.low`.
    var show: (RoadStage.Rest) -> Void = { _ in }

    /// What the cross and Escape do.
    /// - Parameter uncover: ends what lies over the page.
    func leave(_ way: RoadWayOut, uncover: () -> Void) {
        switch way {
        case .cover: uncover()
        case .close: close()
        case .drive:
            goBack()
            show(.low)
        case .ends:
            goBack()
            show(.start)
        }
    }
}

/// What a finger does that pulls the sheet up or down. The page keeps how far it is open.
@MainActor
struct RoadPull {
    /// The points since the finger came down, downwards, and how far the sheet is seen open, which may still be on its
    /// way.
    var moved: (CGFloat, RoadOpening) -> Void = { _, _ in }
    /// The speed in points a second, downwards.
    var ended: (CGFloat) -> Void = { _ in }
    /// A tap on the grabber: to the other end.
    var toggle: () -> Void = {}
}
