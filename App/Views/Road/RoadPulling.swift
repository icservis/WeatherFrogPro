import CoreGraphics

/// How the sheet of a drive stands when a finger comes down on it.
///
/// Kept by the sheet and read only then, so that scrolling draws nothing anew.
@MainActor
final class RoadHold {
    var isAtTop = true
}

/// How far the sheet of a drive is pulled up.
struct RoadOpening: Sendable, Hashable {
    /// From low at 0 to pulled up at 1. Its edge follows.
    var open: CGFloat
    /// Where the sheet has a shorter way than the line of the drive needs, a finger unfolds only as much of the line as
    /// the edge goes, or what lies under it would run away. How much of the others is there, from 0 to 1.
    var rest: CGFloat

    static let low = RoadOpening(open: 0, rest: 0), up = RoadOpening(open: 1, rest: 1)
}

extension RoadStage {
    /// The ways it can be pulled. While what lies on it can still be scrolled to its top, a finger that goes down
    /// scrolls.
    func ways(open: CGFloat, isAtTop: Bool) -> PullWays {
        guard travel > 0 else { return [] }
        var ways: PullWays = []
        if open < 1 { ways.insert(.up) }
        if open > 0, isAtTop { ways.insert(.down) }
        return ways
    }

    /// How much of the line of the drive has unfolded, from 0 to 1. Where the sheet cannot go lower, or need not, it is
    /// always there.
    func unfolded(_ opening: RoadOpening) -> CGFloat {
        guard travel > 0 else { return 1 }
        let share = travel / lineRoom
        return share * opening.open + (1 - share) * opening.rest
    }

    /// How much of the room between the sentence and "Leave" shows the line. The air over "Leave" goes from that of the
    /// folded sheet to that of the open one, so the cut never touches the words.
    func shownLine(open: CGFloat) -> CGFloat { (Self.bandTop + band) * open }

    /// Whether something so high, without the line of the drive, has to be scrolled.
    func scrolls(_ content: CGFloat, _ opening: RoadOpening) -> Bool {
        // The rounding of texts is no reason to scroll.
        height(content, opening) > size.height - safeBottom - edge(open: opening.open) + 1
    }

    /// The same with as much of the line as has unfolded.
    func height(_ content: CGFloat, _ opening: RoadOpening) -> CGFloat {
        content - Self.foldedRoom + room(open: unfolded(opening))
    }
}
