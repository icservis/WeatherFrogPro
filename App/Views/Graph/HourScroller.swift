import SwiftUI

/// The hours, moved sideways with a finger. They move at once, whether or not the finger rested before, and come
/// to rest on a whole hour; a tap brings the hour under it to the line of the reading.
///
/// `strip` is as wide as `road.content`. Where it stands is no state: what must know it asks in a
/// `visualEffect`, as `HourLayers` do. Only the hour is state, in `walk`.
struct HourScroller<Strip: View>: View {
    let road: HourRoad
    @Binding var walk: HourWalk
    @ViewBuilder let strip: Strip

    @State private var position = ScrollPosition()
    @State private var place = ScrollPlace()
    @State private var isFingerMoving = false
    @State private var isAtRest = true
    /// The road the hours were last put on. What they say before that does not count: when the page comes up they
    /// stand at the first hour, and after the phone was turned the old offset would be another hour.
    @State private var stood: HourRoad?
    /// The hour they were put on, until they are there.
    @State private var held: Int?
    /// Where they roll to after a tap, a key or "Now".
    @State private var aim: Int?
    /// When a finger was laid on such a roll and stopped it.
    @State private var stopped: ContinuousClock.Instant?
    /// Whoever rests longer has not tapped, for the system either, which waits three quarters of a second.
    private static var longestTap: Duration { .milliseconds(900) }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let road = road
        ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) { strip }
                .frame(width: road.content, alignment: .topLeading)
                #if os(iOS)
                .background { ScrollFinder(place: place) }
                #endif
                .coordinateSpace(.hours)
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { tap(road.hour(under: $0.location.x)) })
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .scrollTargetBehavior(HourStops(road: road, hour: walk.hour, place: place))
        .onScrollGeometryChange(for: Int.self) { space in
            Int(road.hour(at: space.contentOffset.x).rounded())
        } action: { _, hour in
            if let held {
                if hour == held { self.held = nil }
            } else if stood == road {
                walk.read(hour)
            }
        }
        // After the phone was turned the system once more moves the hours that already stand right.
        .onScrollGeometryChange(for: CGFloat?.self) { space in
            isAtRest ? space.contentOffset.x : nil
        } action: { _, offset in
            guard let offset, aim == nil, stood == road, 0...road.range ~= offset else { return }
            let place = road.offset(of: walk.hour)
            if abs(offset - place) > 0.5 { position.scrollTo(x: place) }
        }
        .onScrollPhaseChange { old, phase, context in
            isFingerMoving = phase == .interacting
            isAtRest = phase == .idle
            if phase != .idle { held = nil }
            if phase == .interacting || phase == .decelerating { stopped = nil }
            if phase != .animating {
                came(to: context.geometry.contentOffset.x, isRoll: old == .animating, isAtRest: phase == .idle)
                aim = nil
            }
        }
        .onChange(of: road, initial: true) {
            stood = road
            // A wish to stand is met with this. One that stayed would hide the next of its kind.
            if case .stand = walk.wish { _ = walk.takeWish() }
            // Turned while they roll, the hours stand where they were going.
            stand(at: aim ?? walk.hour)
        }
        .onChange(of: walk.wish) {
            switch walk.takeWish() {
            case .roll(let hour, let seconds): roll(to: hour, seconds: seconds)
            case .step(let hours): roll(to: (aim ?? walk.hour) + hours)
            case .stand(let hour): stand(at: hour)
            case nil: break
            }
        }
        // A tick only while the finger itself moves the hours, none while they roll.
        .sensoryFeedback(.selection, trigger: walk.hour) { _, _ in isFingerMoving }
        .accessibilityElement()
        // At once, so that the new hour is the one that is spoken.
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: stand(at: walk.hour + 1)
            case .decrement: stand(at: walk.hour - 1)
            @unknown default: break
            }
        }
        .accessibilityScrollAction { edge in
            if edge == (road.isMirrored ? .leading : .trailing) { stand(at: walk.hour + 24) }
            if edge == (road.isMirrored ? .trailing : .leading) { stand(at: walk.hour - 24) }
        }
    }

    /// A touch that stops rolling hours is no tap. After a flick the scroll view sees to that itself, but not
    /// where the page made the hours roll.
    private func tap(_ hour: Int) {
        defer { stopped = nil }
        if let stopped, stopped.duration(to: .now) < Self.longestTap { return }
        roll(to: hour)
    }

    /// A finger can stop a roll of the page between two hours, and nothing more would come of it if it only lies
    /// there.
    private func came(to offset: CGFloat, isRoll: Bool, isAtRest: Bool) {
        if isRoll, let aim, abs(offset - road.offset(of: aim)) > 1 { stopped = .now }
        let whole = road.offset(of: Int(road.hour(at: offset).rounded()))
        // Beyond both ends the scroll view comes back by itself.
        guard isAtRest, 0...road.range ~= offset, abs(offset - whole) > 1 else { return }
        // At once: a roll under a finger that goes on to move the hours would take them from it.
        position.scrollTo(x: whole)
    }

    private func roll(to hour: Int, seconds: Double = HourWalk.tapSeconds) {
        guard !reduceMotion else { return stand(at: hour) }
        let hour = road.held(hour)
        aim = hour
        withAnimation(.easeOut(duration: seconds)) { position.scrollTo(x: road.offset(of: hour)) }
    }

    private func stand(at hour: Int) {
        let hour = road.held(hour)
        aim = nil
        held = hour
        walk.read(hour)
        position.scrollTo(x: road.offset(of: hour))
    }
}
