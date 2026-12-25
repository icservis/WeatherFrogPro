import SwiftUI

/// Draws a motion by the clock, and its rest while nobody can see it or nothing may move.
struct FrogTimeline<Motion: FrogMotion, Content: View>: View {
    let motion: Motion
    let isResting: Bool
    @ViewBuilder let content: (Motion.Pose) -> Content

    @State private var isAway = false
    @State private var isScrolledAway = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isStill = isResting || isAway || isScrolledAway || reduceMotion || FrogStill.isOn
        TimelineView(FrogSchedule(motion: motion, isStill: isStill)) { context in
            content(isStill ? motion.rest : motion.pose(at: context.date.timeIntervalSinceReferenceDate))
        }
        .onScrollVisibilityChange(threshold: 0.05) { isScrolledAway = !$0 }
        .modifier(AttentionObserver { attention, _ in isAway = attention == .hidden })
    }
}

/// `-frogStill YES` keeps every frog still, so that two pictures of a screen can be compared.
enum FrogStill {
    static var isOn: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "frogStill")
        #else
        false
        #endif
    }
}
