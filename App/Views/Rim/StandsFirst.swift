import SwiftUI

extension WindowState {
    /// What lies in front. When it changes a page comes, or goes and leaves the one below.
    struct Front: Hashable {
        var hasPlaces, hasChart, hasSettings, hasMap, hasWarnings, hasRoad: Bool

        /// How long that takes, in seconds: as long as `PageTurn`, `raisedSheet` and the chart move, or in any window
        /// but a phone's the list and what fades in the place of the page.
        func arrival(after old: Front, isPhone: Bool) -> Double {
            let below = arrivalBelow(after: old, isPhone: isPhone)
            // The road is as fast in every window. What it comes over or goes from may take longer.
            return hasRoad == old.hasRoad ? below : max(0.4, below)
        }

        private func arrivalBelow(after old: Front, isPhone: Bool) -> Double {
            if !isPhone { return hasPlaces == old.hasPlaces ? 0.3 : 0.38 }
            if hasPlaces != old.hasPlaces || sheets > old.sheets { return 0.56 }
            return sheets < old.sheets ? 0.42 : 0.4
        }

        private var sheets: Int { [hasSettings, hasMap, hasWarnings].count { $0 } }
    }

    var front: Front {
        Front(
            hasPlaces: showsPlaces || isFinding && layout == .phone, hasChart: page == .chart,
            hasSettings: isShowingSettings, hasMap: isShowingMap, hasWarnings: isShowingWarnings,
            hasRoad: isShowingRoad)
    }
}

/// Lets no finger through while a page comes or goes: the second tap of two quick ones would press what comes to lie
/// under it. VoiceOver and the keyboard press nothing by its place, and go on.
struct StandsFirst: ViewModifier {
    let window: WindowState

    @State private var shield = Shield()

    func body(content: Content) -> some View {
        content
            .overlay {
                // Always there: coming with the animation of the page, it would fade in and take no touch at first.
                Group {
                    #if os(iOS)
                    TouchCover { isUp }
                    #else
                    Color.clear.contentShape(.rect).allowsHitTesting(isUp)
                    #endif
                }
                .ignoresSafeArea()
                .accessibilityHidden(true)
            }
            .onAppear { shield.end(shield.begin(), at: window.front) }
            .onChange(of: window.front) { old, new in
                let change = shield.begin()
                let time = new.arrival(after: old, isPhone: window.layout == .phone)
                Task {
                    try? await Task.sleep(for: .seconds(time))
                    shield.end(change, at: window.front)
                }
            }
    }

    private var isUp: Bool { !shield.isDown(at: window.front) || window.isTurning }
}

#if os(iOS)
/// Asked by every finger that comes. A busy app may have drawn the page some time before the views over it know of the
/// change, and a tap that falls between would go through them.
private struct TouchCover: UIViewRepresentable {
    let isUp: () -> Bool

    func makeUIView(context: Context) -> Cover { Cover() }
    func updateUIView(_ cover: Cover, context: Context) { cover.isUp = isUp }

    final class Cover: UIView {
        var isUp: () -> Bool = { false }

        override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
            isUp() && super.point(inside: point, with: event)
        }
    }
}
#endif

/// Down once what came to the front stands there.
struct Shield {
    /// What stands in front, `nil` while that changes. Compared and not only marked as moving, or a finger could come
    /// between the page and the mark.
    private var settled: WindowState.Front?
    private var changes = 0

    func isDown(at front: WindowState.Front) -> Bool { front == settled }

    /// - Returns: its number. Only the last change ends it.
    mutating func begin() -> Int {
        settled = nil
        changes += 1
        return changes
    }

    mutating func end(_ change: Int, at front: WindowState.Front) {
        if change == changes { settled = front }
    }
}
