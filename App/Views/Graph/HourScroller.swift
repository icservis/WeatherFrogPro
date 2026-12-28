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

    /// What the scroll view says of itself.
    private struct Reading: Equatable {
        /// Under way it would change with every frame. There it is the place of the nearest hour.
        let offset: CGFloat
        /// So that they are looked at once more when they come to rest.
        let isAtRest: Bool
    }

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
                #else
                .background {
                    ScrollFinder(place: place) { offset in
                        // Otherwise the phase is still to come.
                        if isAtRest { came(to: offset, isRoll: false, isAtRest: true) }
                    }
                }
                #endif
                .coordinateSpace(.hours)
                .contentShape(.rect)
                .gesture(SpatialTapGesture().onEnded { tap(road.hour(under: $0.location.x)) })
        }
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .scrollPosition($position)
        .scrollTargetBehavior(HourStops(road: road, hour: walk.hour, place: place))
        .onScrollGeometryChange(for: Reading.self) { space in
            let offset = space.contentOffset.x
            let hour = Int(road.hour(at: offset).rounded())
            return Reading(offset: isAtRest ? offset : road.offset(of: hour), isAtRest: isAtRest)
        } action: { _, reading in
            // Asked now and not above: a finger has moved the hours a little before the scroll view tells its phase,
            // and that phase is over when the page scrolls under the finger.
            follow(reading.offset, isAtRest: isAtRest && !place.isMoving)
        }
        .onScrollPhaseChange { old, phase, context in
            isFingerMoving = phase == .interacting
            isAtRest = phase == .idle
            if phase == .interacting || phase == .decelerating { stopped = nil }
            if old != .idle, phase != .animating {
                came(to: context.geometry.contentOffset.x, isRoll: old == .animating, isAtRest: phase == .idle)
            }
            held = nil
        }
        .onChange(of: road, initial: true) {
            stood = road
            // Under a finger that stays the system would move them later on, and SwiftUI would not hear of it.
            place.letGo()
            // A wish to stand is met with this. One that stayed would hide the next of its kind.
            if case .stand = walk.wish { _ = walk.takeWish() }
            // Turned while they roll, the hours stand where they were going.
            stand(at: aim ?? walk.hour)
        }
        .task(id: road) {
            // Where roads follow each other at once SwiftUI can lose a scroll and takes the hours for standing right.
            guard (try? await Task.sleep(for: .milliseconds(100))) != nil, isAtRest, !place.isMoving else { return }
            if let offset = place.offset { follow(offset, isAtRest: true) }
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

    /// The only answer to a movement: two, one that read the hour and one that put the hours back, answered each other.
    private func follow(_ offset: CGFloat, isAtRest: Bool) {
        guard stood == road else { return }
        switch HourAnswer(road, hour: walk.hour, offset: offset, isAtRest: isAtRest) {
        case .read(let hour):
            guard let held else { return walk.read(hour) }
            // Under a finger or a wheel they are there. A roll that goes on may only pass by.
            if hour == held, isFingerMoving || place.isMoving { self.held = nil }
        case .putBack(let offset):
            // A roll that has not begun yet.
            if aim == nil { position.scrollTo(x: offset) }
        case nil: break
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
        aim = nil
        // The last way of the hours may not have been told yet.
        follow(offset, isAtRest: false)
        // At once: a roll under a finger that goes on to move the hours would take them from it.
        if isAtRest { follow(offset, isAtRest: true) }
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
