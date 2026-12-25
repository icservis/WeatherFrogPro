import SwiftUI

/// Never leaves the page half way between the big number and the header.
struct RimStop: ScrollTargetBehavior {
    let travel: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.y = rest(at: target.rect.minY, velocity: context.velocity.dy)
    }

    /// Where a scroll that would end at `y` ends instead: on, back, or to the nearer end.
    func rest(at y: CGFloat, velocity: CGFloat) -> CGFloat {
        guard y > 0, y < travel else { return y }
        if velocity > 0.2 { return travel }
        if velocity < -0.2 { return 0 }
        return y > travel / 2 ? travel : 0
    }
}
