import CoreGraphics

/// The ways in which a finger may pull a sheet.
struct PullWays: OptionSet, Sendable, Hashable {
    let rawValue: Int

    static let down = PullWays(rawValue: 1)
    static let up = PullWays(rawValue: 2)

    /// Whether a finger pulls that sets out at so many points a second. One that goes sideways does not.
    func begins(_ speed: CGPoint) -> Bool {
        abs(speed.y) > abs(speed.x) && contains(speed.y > 0 ? .down : .up)
    }

    /// The points that count, downwards, of a finger that has gone so far. Never against the way.
    func held(_ points: CGFloat) -> CGFloat {
        if !contains(.up) { return max(0, points) }
        return contains(.down) ? points : min(0, points)
    }
}
