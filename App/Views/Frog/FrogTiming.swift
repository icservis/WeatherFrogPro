import Foundation

/// How the frog on the edge feels, which follows from the weather.
enum FrogMood: String, CaseIterable, Sendable {
    /// Any weather worth looking at.
    case awake
    /// Rain: drops make him blink more often.
    case rainy
    /// Heat: now and then his eyes are half shut for a while.
    case squinting
    /// Night and frost: half open.
    case sleepy
    /// There is no weather to show.
    case asleep
}

/// The three drawings of his eyes, from closed to open.
enum FrogEyes: Int, Comparable, Sendable {
    case closed, half, open

    static func < (left: Self, right: Self) -> Bool { left.rawValue < right.rawValue }
}

/// What can be seen of the frog on the edge at one moment.
struct FrogPose: Sendable, Hashable {
    var eyes: FrogEyes
    /// Which picture of the lifted finger, 0 when it lies on the edge.
    var finger = 0
    /// How much air he has taken in, from 0 to 1.
    var breath = 0.0
}

/// Something that moves by the clock and knows when it has to be drawn again.
protocol FrogMotion: Sendable, Hashable {
    associatedtype Pose: Hashable

    /// How it looks when nothing may move.
    var rest: Pose { get }
    /// Times are seconds since the reference date.
    func pose(at time: TimeInterval) -> Pose
    /// The next moment with another pose, always later than `time`.
    func nextChange(after time: TimeInterval) -> TimeInterval
}

/// When the frog on the edge moves. The same seed and moment always give the same pose, and nothing
/// is remembered in between, so a view may ask for any moment in any order.
struct FrogTiming: FrogMotion {
    var mood: FrogMood
    var seed: UInt64
    /// The last tap on him, which he answers with a blink.
    var tap: TimeInterval?

    static let fingerPictures = 5
    /// How long one picture lasts while he breathes, in seconds.
    static let frame = 1.0 / 30

    var rest: FrogPose {
        switch mood {
        case .awake, .rainy, .squinting: FrogPose(eyes: .open)
        case .sleepy: FrogPose(eyes: .half)
        case .asleep: FrogPose(eyes: .closed)
        }
    }

    func pose(at time: TimeInterval) -> FrogPose {
        var pose = rest
        if squints(near: time).contains(where: { $0.contains(time) }) { pose.eyes = .half }
        let lids = blinks(near: time).compactMap { $0.value(at: time) }.min() ?? .open
        pose.eyes = min(pose.eyes, lids)
        if let answer = answer?.value(at: time) {
            // Asleep he opens his eyes a little instead.
            pose.eyes = mood == .asleep ? answer : min(pose.eyes, answer)
        }
        pose.finger = fingers(near: time).compactMap { $0.value(at: time) }.max() ?? 0
        if let breath = breaths(near: time).first(where: { $0.contains(time) }) {
            let share = (time - breath.lowerBound) / (breath.upperBound - breath.lowerBound)
            pose.breath = pow(sin(share * .pi), 2)
        }
        return pose
    }

    func nextChange(after time: TimeInterval) -> TimeInterval {
        var changes = squints(near: time).flatMap { [$0.lowerBound, $0.upperBound] }
        changes += blinks(near: time).flatMap(\.times)
        changes += fingers(near: time).flatMap(\.times)
        changes += answer?.times ?? []
        for breath in breaths(near: time) {
            changes.append(breath.contains(time) ? min(time + Self.frame, breath.upperBound) : breath.lowerBound)
        }
        // Every mood blinks or breathes in one of the next slots, so there is always a later change.
        return changes.filter { $0 > time }.min() ?? time + 1
    }

    // MARK: Blinking

    /// He blinks once in every slot, up to `spread` after its start.
    private var blinkSlot: (length: Double, spread: Double)? {
        switch mood {
        case .awake, .squinting: (5.5, 2.5)
        case .rainy: (3.6, 1.2)
        case .sleepy: (6, 2)
        case .asleep: nil
        }
    }

    private static let blink = Steps<FrogEyes>([(0, .half), (0.05, .closed), (0.12, .half)], end: 0.19)
    private static let slowBlink = Steps<FrogEyes>([(0, .closed)], end: 0.28)
    private static let peek = Steps<FrogEyes>([(0, .half)], end: 0.5)

    private func blinkStart(_ slot: Int) -> TimeInterval? {
        guard let blinkSlot else { return nil }
        return Double(slot) * blinkSlot.length + blinkSlot.spread * chance(slot, .blink)
    }

    private func blinks(near time: TimeInterval) -> [Steps<FrogEyes>] {
        slots(near: time, length: blinkSlot?.length).flatMap { slot -> [Steps<FrogEyes>] in
            guard let start = blinkStart(slot) else { return [] }
            // Not again right after the blink that answers a tap.
            if let tap, start > tap - 0.6, start < tap + 2 { return [] }
            if mood == .sleepy { return [Self.slowBlink.moved(to: start)] }
            let isDouble = chance(slot, .double) < 0.15
            return [Self.blink.moved(to: start)] + (isDouble ? [Self.blink.moved(to: start + 0.32)] : [])
        }
    }

    private var answer: Steps<FrogEyes>? {
        guard let tap else { return nil }
        return switch mood {
        case .asleep: Self.peek.moved(to: tap)
        case .sleepy: Self.slowBlink.moved(to: tap)
        default: Self.blink.moved(to: tap)
        }
    }

    // MARK: The rest of him

    /// Up slowly, down with a tap. Between two blinks, because the pictures of it have open eyes.
    private static let lift = Steps<Int>(
        [(0, 1), (0.05, 2), (0.1, 3), (0.15, 4), (0.21, 5), (0.36, 4), (0.4, 2)], end: 0.44)

    private func fingers(near time: TimeInterval) -> [Steps<Int>] {
        guard mood == .awake || mood == .rainy else { return [] }
        return slots(near: time, length: blinkSlot?.length).compactMap { slot in
            guard let blink = blinkStart(slot), chance(slot, .finger) < 0.25 else { return nil }
            let start = blink + 1.2
            if let tap, start > tap - 0.5, start < tap + 0.3 { return nil }
            return Self.lift.moved(to: start)
        }
    }

    private func squints(near time: TimeInterval) -> [Range<TimeInterval>] {
        guard mood == .squinting else { return [] }
        return slots(near: time, length: 15).map { slot in
            let start = Double(slot) * 15 + 6 * chance(slot, .squint)
            return start..<start + 5
        }
    }

    private func breaths(near time: TimeInterval) -> [Range<TimeInterval>] {
        let (length, duration) = switch mood {
        case .awake, .rainy, .squinting: (17.0, 2.6)
        case .sleepy: (13.0, 3.0)
        case .asleep: (9.0, 3.4)
        }
        return slots(near: time, length: length).map { slot in
            let start = Double(slot) * length + 2 * chance(slot, .breath)
            return start..<start + duration
        }
    }

    // MARK: Chance

    private enum Matter: UInt64 {
        case blink = 1, double, finger, squint, breath
    }

    /// Between 0 and 1, always the same for the same slot.
    private func chance(_ slot: Int, _ matter: Matter) -> Double {
        var mixed = seed &+ UInt64(bitPattern: Int64(slot)) &* 0x9E37_79B9_7F4A_7C15 &+ matter.rawValue << 56
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((mixed ^ (mixed >> 31)) >> 11) / Double(1 << 53)
    }

    /// The slot of this moment with its neighbours: a movement may reach over the end of its own.
    private func slots(near time: TimeInterval, length: Double?) -> [Int] {
        guard let length else { return [] }
        let slot = Int((time / length).rounded(.down))
        return [slot - 1, slot, slot + 1]
    }
}

/// When the waiting frog drums on his watch and blinks.
struct WaitingTiming: FrogMotion {
    struct Pose: Hashable, Sendable {
        var eyes = FrogEyes.open
        /// How far each finger is lifted, from 0 to 1, the first finger first.
        var fingers = [0.0, 0, 0, 0]

        var isDrumming: Bool { fingers.contains { $0 > 0 } }
    }

    var seed: UInt64

    /// Two rolls from the little finger to the first, then a pause.
    static let round = 3.2
    static let lift = 0.3
    static let nextFinger = 0.1
    static let secondRoll = 0.52
    static let drumming = secondRoll + 3 * nextFinger + lift
    static let frame = 1.0 / 60

    var rest: Pose { Pose() }

    private var blinking: FrogTiming { FrogTiming(mood: .awake, seed: seed) }

    func pose(at time: TimeInterval) -> Pose {
        let moment = time - roundStart(time)
        let fingers = (0..<4).map { finger in
            let own = moment - Double(3 - finger) * Self.nextFinger
            return max(Self.height(own), Self.height(own - Self.secondRoll))
        }
        return Pose(eyes: blinking.pose(at: time).eyes, fingers: fingers)
    }

    func nextChange(after time: TimeInterval) -> TimeInterval {
        let start = roundStart(time)
        let end = start + Self.drumming
        let drum = time < end ? min(time + Self.frame, end) : start + Self.round
        // The breathing and the finger of the other frog are no reason to draw this one.
        var blink = blinking.nextChange(after: time)
        while blink < drum, blinking.pose(at: blink).eyes == blinking.pose(at: time).eyes {
            blink = blinking.nextChange(after: blink)
        }
        return min(drum, blink)
    }

    private func roundStart(_ time: TimeInterval) -> TimeInterval {
        (time / Self.round).rounded(.down) * Self.round
    }

    /// Up gently, down with a tap.
    private static func height(_ time: TimeInterval) -> Double {
        guard time > 0, time < lift else { return 0 }
        guard time >= 0.19 else {
            let share = time / 0.19
            return share * share * (3 - 2 * share)
        }
        return 1 - pow((time - 0.19) / 0.11, 2)
    }
}

/// Values that follow each other at fixed times, and nothing before and after.
private struct Steps<Value: Sendable>: Sendable {
    private var steps: [(time: TimeInterval, value: Value)]
    private var end: TimeInterval

    init(_ steps: [(TimeInterval, Value)], end: TimeInterval) {
        self.steps = steps.map { (time: $0.0, value: $0.1) }
        self.end = end
    }

    var times: [TimeInterval] { steps.map(\.time) + [end] }

    func moved(to start: TimeInterval) -> Self {
        Self(steps.map { ($0.time + start, $0.value) }, end: end + start)
    }

    func value(at time: TimeInterval) -> Value? {
        time < end ? steps.last { $0.time <= time }?.value : nil
    }
}
