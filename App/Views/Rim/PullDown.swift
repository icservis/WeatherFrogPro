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

/// What a finger does that pulls a sheet, counted downwards.
struct SheetPull {
    /// The ways a pull may go that begins at a height in the window.
    let ways: @MainActor (_ height: CGFloat) -> PullWays
    let changed: (CGFloat) -> Void
    /// The points pulled and the speed in points a second, both 0 when the system took the finger away.
    let ended: (CGFloat, CGFloat) -> Void
}

extension SheetPull {
    /// Of a raised sheet, which only goes down.
    init(
        room: PullRoom, motion: SheetMotion, changed: @escaping (CGFloat) -> Void,
        ended: @escaping (CGFloat, CGFloat) -> Void
    ) {
        self.init(
            ways: { motion.canPull(from: $0, depth: room.depth) ? .down : [] }, changed: changed, ended: ended)
    }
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
/// Begins only with a pull that goes one of its ways, before the page under the finger scrolls. SwiftUI's own drag
/// cannot be put before a scroll view without stopping it.
private struct PullDown: UIGestureRecognizerRepresentable {
    let pull: SheetPull

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var pull: SheetPull?
        /// Those of the pull that is under way.
        var ways: PullWays = []

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer, let pull else { return false }
            // SwiftUI puts the recognizer on the view of the whole window, not on one of the sheet.
            let window = pan.view?.window
            let speed = pan.velocity(in: window)
            let start = pan.location(in: window).y - pan.translation(in: window).y
            ways = pull.ways(start)
            return ways.begins(speed)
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
        let pulled = context.coordinator.ways.held(recognizer.translation(in: window).y)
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
    @State private var ways: PullWays = []

    func body(content: Content) -> some View {
        content
            .gesture(
                DragGesture(minimumDistance: 6, coordinateSpace: .global)
                    .updating($isPulling) { _, state, _ in state = true }
                    .onChanged { drag in
                        if hasEnded { ways = pull.ways(drag.startLocation.y) }
                        guard !ways.isEmpty else { return }
                        hasEnded = false
                        pull.changed(ways.held(drag.translation.height))
                    }
                    .onEnded { drag in
                        guard !hasEnded else { return }
                        hasEnded = true
                        pull.ended(ways.held(drag.translation.height), drag.velocity.height)
                    })
            .onChange(of: isPulling) { if !isPulling, !hasEnded { pull.ended(0, 0) } }
    }
}
#endif
