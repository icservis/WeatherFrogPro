import SwiftUI

/// Every movement ends on a whole hour, and a flick rolls out no further than a day beyond the finger.
struct HourStops: ScrollTargetBehavior {
    let road: HourRoad
    /// The hour that is read. After a quick flick it is a few hours behind the finger, because the page hears of
    /// the finger's last way only with the next frame.
    let hour: Int
    let place: ScrollPlace

    static let farthest: CGFloat = 24

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        // Without speed it is a finger that rested before it left, or the page itself, which may go anywhere.
        let finger = context.velocity.dx == 0 ? nil : place.offset.map(road.hour(at:)) ?? CGFloat(hour)
        target.rect.origin.x = road.offset(of: Self.rest(road, at: target.rect.minX, finger: finger))
    }

    /// The hour to rest on.
    /// - Parameters:
    ///   - offset: where the movement would end by itself.
    ///   - finger: the hour, with its fraction, at which a finger let go.
    static func rest(_ road: HourRoad, at offset: CGFloat, finger: CGFloat?) -> Int {
        let wanted = road.hour(at: offset).rounded()
        guard let finger else { return Int(wanted) }
        return Int(min(max(wanted, (finger - farthest).rounded(.up)), (finger + farthest).rounded(.down)))
    }
}

/// What follows from where the hours stand. Under way the offset says which hour is read; at rest the hour says where
/// the offset belongs, for then only the system moves them, once more after the phone was turned. An hour read at rest
/// would give the next answer another aim, and that one the next, without an end.
enum HourAnswer: Sendable, Hashable {
    case read(Int)
    case putBack(to: CGFloat)

    init?(_ road: HourRoad, hour: Int, offset: CGFloat, isAtRest: Bool) {
        guard isAtRest else {
            self = .read(Int(road.hour(at: offset).rounded()))
            return
        }
        let place = road.offset(of: hour)
        // Beyond both ends the scroll view comes back by itself, and it rests on whole pixels only.
        guard 0...road.range ~= offset, abs(offset - place) > 0.5 else { return nil }
        self = .putBack(to: place)
    }
}

/// How far a scroll view is moved at this very moment. SwiftUI says it only once a frame, too late for the
/// moment a finger lets go.
final class ScrollPlace: Sendable {
    #if os(iOS)
    @MainActor fileprivate weak var view: UIScrollView?

    var offset: CGFloat? {
        // The system may ask from elsewhere while it lays out, never when a finger lets go.
        guard Thread.isMainThread else { return nil }
        return MainActor.assumeIsolated { view?.contentOffset.x }
    }

    /// Whether a finger lies on it or a flick still rolls out.
    @MainActor var isMoving: Bool { view.map { $0.isTracking || $0.isDragging || $0.isDecelerating } ?? false }

    /// Takes them from a finger, which has to come again.
    @MainActor func letGo() {
        guard let view, view.isTracking else { return }
        view.panGestureRecognizer.isEnabled = false
        view.panGestureRecognizer.isEnabled = true
    }
    #else
    var offset: CGFloat? { nil }
    @MainActor func letGo() {}

    /// Whether a wheel or a trackpad moves it. SwiftUI calls that over when the page scrolls in between.
    @MainActor fileprivate(set) var isMoving = false
    #endif
}

#if os(iOS)
/// Lies in the content of a scroll view and tells `place` which one that is.
struct ScrollFinder: UIViewRepresentable {
    let place: ScrollPlace

    func makeUIView(context: Context) -> Finder { Finder(place) }
    func updateUIView(_ view: Finder, context: Context) {}

    final class Finder: UIView {
        private let place: ScrollPlace

        init(_ place: ScrollPlace) {
            self.place = place
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            place.view = sequence(first: self as UIView, next: \.superview)
                .lazy.compactMap { $0 as? UIScrollView }.first
        }
    }
}
#else
/// Lies in the content of a scroll view and tells `place` whether somebody moves it, and when that is over.
struct ScrollFinder: NSViewRepresentable {
    let place: ScrollPlace
    let rests: (CGFloat) -> Void

    func makeNSView(context: Context) -> Finder { Finder(place) }
    func updateNSView(_ view: Finder, context: Context) { view.rests = rests }

    final class Finder: NSView {
        private let place: ScrollPlace
        var rests: (CGFloat) -> Void = { _ in }

        init(_ place: ScrollPlace) {
            self.place = place
            super.init(frame: .zero)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            place.isMoving = false
            guard window != nil, let scroll = enclosingScrollView else { return }
            center.addObserver(
                self, selector: #selector(starts), name: NSScrollView.willStartLiveScrollNotification, object: scroll)
            center.addObserver(
                self, selector: #selector(ends), name: NSScrollView.didEndLiveScrollNotification, object: scroll)
        }

        @objc private func starts() { place.isMoving = true }

        @objc private func ends() {
            place.isMoving = false
            if let scroll = enclosingScrollView { rests(scroll.contentView.bounds.minX) }
        }
    }
}
#endif
