import SwiftUI

/// A finger that moves something in the list, which must not scroll then.
struct TouchPan {
    /// Whether a movement may begin, by the way it took so far.
    var begins: (CGVector) -> Bool = { _ in true }
    /// How far from where it began.
    let changed: (CGSize) -> Void
    /// How far, and how fast, or `nil` when the system took the finger away.
    let ended: ((moved: CGSize, speed: CGVector)?) -> Void

    /// To the side and not up or down: a slanted movement scrolls the list.
    static func isSideways(_ way: CGVector) -> Bool { abs(way.dx) > abs(way.dy) * 1.2 }
}

extension View {
    /// A finger that goes to the side over buttons in a page that scrolls up and down has pressed none of them.
    func ignoresSidewaysStrokes() -> some View {
        #if os(iOS)
        pans(TouchPan(begins: TouchPan.isSideways, changed: { _ in }, ended: { _ in }))
        #else
        self
        #endif
    }

    func pans(_ pan: TouchPan, isEnabled: Bool = true) -> some View {
        #if os(iOS)
        gesture(PanBeforeScroll(pan: pan, isEnabled: isEnabled))
        #else
        // Before the button under it, which would keep the mouse until it is let go and then open the place.
        highPriorityGesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .global)
                .onChanged { drag in
                    let start = CGVector(dx: drag.translation.width, dy: drag.translation.height)
                    if pan.begins(start) || abs(start.dx) > 20 { pan.changed(drag.translation) }
                }
                .onEnded { pan.ended(($0.translation, CGVector(dx: $0.velocity.width, dy: $0.velocity.height))) },
            isEnabled: isEnabled)
        #endif
    }
}

#if os(iOS)
/// SwiftUI's own drag cannot be put before a scroll view without stopping it.
private struct PanBeforeScroll: UIGestureRecognizerRepresentable {
    let pan: TouchPan
    let isEnabled: Bool

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var pan: TouchPan?

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let recognizer = recognizer as? UIPanGestureRecognizer, let pan else { return false }
            // Not its speed, which a quick flick does not have yet.
            let way = recognizer.translation(in: recognizer.view?.window)
            return pan.begins(CGVector(dx: way.x, dy: way.y))
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let recognizer = UIPanGestureRecognizer()
        recognizer.maximumNumberOfTouches = 1
        recognizer.delegate = context.coordinator
        context.coordinator.pan = pan
        recognizer.isEnabled = isEnabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {
        context.coordinator.pan = pan
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        // Not in the view, which goes along.
        let window = recognizer.view?.window
        let moved = recognizer.translation(in: window)
        let speed = recognizer.velocity(in: window)
        switch recognizer.state {
        case .began, .changed: pan.changed(CGSize(width: moved.x, height: moved.y))
        case .ended:
            pan.ended((CGSize(width: moved.x, height: moved.y), CGVector(dx: speed.x, dy: speed.y)))
        case .cancelled, .failed: pan.ended(nil)
        default: break
        }
    }
}
#endif
