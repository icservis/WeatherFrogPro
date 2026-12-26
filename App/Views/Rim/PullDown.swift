import SwiftUI

/// How far down on a raised sheet a pull may begin. Kept by the page on it, read when a finger comes down.
@MainActor
final class PullRoom {
    static let head: CGFloat = 90
    /// Only the head, unless the page is scrolled to its top.
    var depth = PullRoom.head
}

extension EnvironmentValues {
    /// Set for the page on a raised sheet.
    @Entry var pullRoom: PullRoom?
}

/// What a finger does that pulls a raised sheet down.
struct SheetPull {
    let room: PullRoom
    let motion: SheetMotion
    let changed: (CGFloat) -> Void
    /// The points pulled and the speed in points a second, both 0 when the system took the finger away.
    let ended: (CGFloat, CGFloat) -> Void

    /// - Parameter height: in the window.
    @MainActor func canBegin(at height: CGFloat) -> Bool { motion.canPull(from: height, depth: room.depth) }
}

extension View {
    func pulls(_ pull: SheetPull) -> some View {
        #if os(iOS)
        gesture(PullDown(pull: pull))
        #else
        modifier(PullWithPointer(pull: pull))
        #endif
    }
}

#if os(iOS)
/// Begins only with a downward pull, before the page under the finger scrolls. SwiftUI's own drag cannot be put
/// before a scroll view without stopping it.
private struct PullDown: UIGestureRecognizerRepresentable {
    let pull: SheetPull

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var pull: SheetPull?

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let pull else { return false }
            // SwiftUI puts the recognizer on the view of the whole window, not on one of the sheet.
            let window = pan.view?.window
            let speed = pan.velocity(in: window)
            let start = pan.location(in: window).y - pan.translation(in: window).y
            return speed.y > abs(speed.x) && pull.canBegin(at: start)
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            // A scrolling page, or a map, which is no scroll view.
            other is UIPanGestureRecognizer
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        context.coordinator.pull = pull
        return pan
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.pull = pull
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // Not in the view, which goes along.
        let window = recognizer.view?.window
        let pulled = max(0, recognizer.translation(in: window).y)
        switch recognizer.state {
        case .changed: pull.changed(pulled)
        case .ended: pull.ended(pulled, recognizer.velocity(in: window).y)
        case .cancelled, .failed: pull.ended(0, 0)
        default: break
        }
    }
}
#else
/// The pointer takes the sheet by its head. The page under it scrolls with the wheel.
private struct PullWithPointer: ViewModifier {
    let pull: SheetPull

    @GestureState private var isPulling = false
    @State private var hasEnded = true

    func body(content: Content) -> some View {
        content
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($isPulling) { _, state, _ in state = true }
                    .onChanged { drag in
                        guard pull.canBegin(at: drag.startLocation.y) else { return }
                        hasEnded = false
                        pull.changed(max(0, drag.translation.height))
                    }
                    .onEnded { drag in
                        guard !hasEnded else { return }
                        hasEnded = true
                        pull.ended(max(0, drag.translation.height), drag.velocity.height)
                    })
            .onChange(of: isPulling) { if !isPulling, !hasEnded { pull.ended(0, 0) } }
    }
}
#endif
