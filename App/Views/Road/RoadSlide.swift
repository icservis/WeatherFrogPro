import SwiftUI

/// What a finger does on something that slides sideways, in points from its left side.
struct RoadSlide {
    /// Where the finger came down and where it is now. A tap comes down and stays.
    let moved: (_ start: CGFloat, _ place: CGFloat) -> Void
    /// Also when the system took the finger away.
    let ended: () -> Void
}

extension View {
    /// Takes taps and what goes sideways. Up and down is left to the sheet, which is pulled or scrolls.
    func slides(_ slide: RoadSlide) -> some View {
        #if os(iOS)
        gesture(SidePan(slide: slide))
            .simultaneousGesture(SpatialTapGesture().onEnded { tap in
                slide.moved(tap.location.x, tap.location.x)
                slide.ended()
            })
        #else
        gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { slide.moved($0.startLocation.x, $0.location.x) }
                .onEnded { _ in slide.ended() })
        #endif
    }
}

#if os(iOS)
/// SwiftUI's own drag would take every finger, also one that wants to pull the sheet.
private struct SidePan: UIGestureRecognizerRepresentable {
    let slide: RoadSlide

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
            let speed = pan.velocity(in: pan.view?.window)
            return abs(speed.x) > abs(speed.y)
        }

        func gestureRecognizer(
            _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            // Not the pull of the sheet, which already asks this one to wait for it. Each would wait for the other.
            (other.view as? UIScrollView)?.panGestureRecognizer === other
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        let place = context.converter.localLocation.x
        switch recognizer.state {
        case .began, .changed:
            slide.moved(place - recognizer.translation(in: recognizer.view?.window).x, place)
        case .ended, .cancelled, .failed: slide.ended()
        default: break
        }
    }
}
#endif
