import CoreGraphics

/// Where the knob of the slider for leaving stands, on a track whose ends it does not pass.
struct RoadKnob: Sendable, Hashable {
    let width: CGFloat
    /// The day begins at the right.
    let isMirrored: Bool

    static let size: CGFloat = 28

    /// Its middle, from the left side of the track.
    func x(_ share: Double) -> CGFloat {
        let x = Self.size / 2 + share * (width - Self.size)
        return isMirrored ? width - x : x
    }

    func share(at x: CGFloat) -> Double {
        let share = (x - Self.size / 2) / max(1, width - Self.size)
        return min(1, max(0, isMirrored ? 1 - share : share))
    }

    /// How far beside its middle a finger has the knob. One that came down elsewhere has it in the middle, so it comes
    /// to the finger; else it would jump as soon as one touches it.
    func grip(at start: CGFloat, knob share: Double) -> CGFloat {
        let beside = start - x(share)
        return abs(beside) <= 22 ? beside : 0
    }
}
