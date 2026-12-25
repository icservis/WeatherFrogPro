import Foundation
import SwiftUI
import Testing

struct FrogTimingTests {
    private static let start = 820_000_000.0
    private static let seeds: [UInt64] = [0, 1, 2013, .max]

    /// Every pose of five minutes, as the view would draw it.
    private func poses<Motion: FrogMotion>(
        _ motion: Motion, seconds: Double = 300
    ) -> [(time: TimeInterval, pose: Motion.Pose)] {
        var time = Self.start
        var poses = [(time: time, pose: motion.pose(at: time))]
        while time < Self.start + seconds {
            time = motion.nextChange(after: time)
            poses.append((time, motion.pose(at: time)))
        }
        return poses
    }

    private func blinks(_ timing: FrogTiming) -> [TimeInterval] {
        let poses = poses(timing)
        return zip(poses, poses.dropFirst())
            .filter { $0.pose.eyes != .closed && $1.pose.eyes == .closed }
            .map(\.1.time)
    }

    /// Counted from the beginning of one blink to the next, and a double one is one of them.
    @Test(arguments: [(FrogMood.awake, 3.0), (.squinting, 3), (.sleepy, 3), (.rainy, 2)], seeds)
    func blinksAreThreeToEightSecondsApartOrDoubleAndInRainAtLeastTwo(mood: (FrogMood, Double), seed: UInt64) {
        let (mood, shortest) = mood
        let all = blinks(FrogTiming(mood: mood, seed: seed))
        let isSecond = [false] + zip(all, all.dropFirst()).map { $1 - $0 < 0.33 }
        let blinks = zip(all, isSecond).filter { !$1 }.map(\.0)
        let gaps = zip(blinks, blinks.dropFirst()).map { $1 - $0 }
        #expect(gaps.count > 30)
        #expect(gaps.allSatisfy { $0 >= shortest - 0.001 && $0 <= 8.001 })
        let doubles = isSecond.count { $0 }
        #expect(doubles < blinks.count / 3)
        #expect(mood != .sleepy || doubles == 0)
    }

    /// Between two blinks he keeps his eyes half shut for a while, but not most of the time.
    @Test(arguments: FrogMood.allCases, seeds) func onlyHeatMakesHimSquint(mood: FrogMood, seed: UInt64) {
        let poses = poses(FrogTiming(mood: mood, seed: seed))
        var half = 0.0
        for (now, next) in zip(poses, poses.dropFirst()) where now.pose.eyes == .half { half += next.time - now.time }
        switch mood {
        case .squinting: #expect((60.0...150).contains(half))
        case .sleepy: #expect(half > 270)
        case .awake, .rainy, .asleep: #expect(half < 30)
        }
    }

    @Test(arguments: FrogMood.allCases, seeds) func heBreathesInEveryMood(mood: FrogMood, seed: UInt64) {
        let breaths = poses(FrogTiming(mood: mood, seed: seed)).map(\.pose.breath)
        let deep = zip(breaths, breaths.dropFirst()).count { $0 <= 0.9 && $1 > 0.9 }
        #expect((14...36).contains(deep))
        // In and out without a jump.
        #expect(zip(breaths, breaths.dropFirst()).allSatisfy { abs($0 - $1) < 0.06 })
    }

    @Test(arguments: seeds) func rainMakesHimBlinkMoreOften(seed: UInt64) {
        #expect(blinks(FrogTiming(mood: .rainy, seed: seed)).count
            > blinks(FrogTiming(mood: .awake, seed: seed)).count * 5 / 4)
    }

    /// The eyes never jump from open to closed: the half-open drawing is always between.
    @Test(arguments: [FrogMood.awake, .rainy, .squinting], seeds)
    func everyBlinkPassesTheHalfOpenDrawing(mood: FrogMood, seed: UInt64) {
        let poses = poses(FrogTiming(mood: mood, seed: seed))
        #expect(zip(poses, poses.dropFirst()).allSatisfy {
            abs($0.pose.eyes.rawValue - $1.pose.eyes.rawValue) <= 1
        })
    }

    @Test(arguments: FrogMood.allCases, seeds) func eyesFollowTheMood(mood: FrogMood, seed: UInt64) {
        let eyes = Set(poses(FrogTiming(mood: mood, seed: seed)).map(\.pose.eyes))
        switch mood {
        case .awake, .rainy, .squinting: #expect(eyes == [.open, .half, .closed])
        case .sleepy: #expect(eyes == [.half, .closed])
        case .asleep: #expect(eyes == [.closed])
        }
    }

    @Test(arguments: seeds) func theFingerLiftsOnlyUnderOpenEyes(seed: UInt64) {
        let poses = poses(FrogTiming(mood: .awake, seed: seed)).map(\.pose)
        let lifted = poses.filter { $0.finger > 0 }
        #expect(!lifted.isEmpty)
        #expect(lifted.allSatisfy { $0.eyes == .open && $0.finger <= FrogTiming.fingerPictures })
    }

    @Test(arguments: FrogMood.allCases, seeds) func mostOfTheTimeNothingMoves(mood: FrogMood, seed: UInt64) {
        let poses = poses(FrogTiming(mood: mood, seed: seed))
        let still = zip(poses, poses.dropFirst()).map { $1.time - $0.time }.filter { $0 > 0.3 }.reduce(0, +)
        #expect(still > 300 * 0.6)
        #expect(poses.allSatisfy { (0...1).contains($0.pose.breath) })
    }

    /// Nothing changes before the moment that was announced, and time always goes on.
    @Test(arguments: FrogMood.allCases) func noChangeIsMissed(mood: FrogMood) {
        let timing = FrogTiming(mood: mood, seed: 5, tap: Self.start + 20)
        for step in 0..<3000 {
            let time = Self.start + Double(step) * 0.01
            let next = timing.nextChange(after: time)
            #expect(next > time)
            guard next > time + 0.011 else { continue }
            let now = timing.pose(at: time)
            let soon = timing.pose(at: time + 0.01)
            #expect(now.eyes == soon.eyes && now.finger == soon.finger)
            // Breathing is drawn in steps of its own.
            #expect(now.breath == soon.breath || next <= time + FrogTiming.frame + 0.001)
        }
    }

    /// Between two moments that were announced the waiting frog looks the same, or is drumming.
    @Test(arguments: seeds) func noChangeOfTheWaitingFrogIsMissed(seed: UInt64) {
        let timing = WaitingTiming(seed: seed)
        let poses = poses(timing, seconds: 60)
        #expect(zip(poses, poses.dropFirst()).allSatisfy { now, next in
            stride(from: now.time, to: next.time - 0.002, by: 0.005).allSatisfy { time in
                let between = timing.pose(at: time)
                return between.eyes == now.pose.eyes
                    && (between.fingers == now.pose.fingers || next.time <= now.time + WaitingTiming.frame + 0.001)
            }
        })
        // His pauses are pauses: he is asked for a picture only when something moves.
        #expect(poses.count < Int(60 * WaitingTiming.drumming / WaitingTiming.round / WaitingTiming.frame) + 200)
    }

    @Test func hisAnswerFollowsTheSettings() {
        #expect(FrogAnswer(isMoving: true, isSoundOn: true) == .blinkAndCroak)
        #expect(FrogAnswer(isMoving: true, isSoundOn: false) == .blink)
        #expect(FrogAnswer(isMoving: false, isSoundOn: true) == .croak)
        #expect(FrogAnswer(isMoving: false, isSoundOn: false) == nil)
    }

    @Test(arguments: FrogMood.allCases) func aTapIsAnsweredWithOneBlink(mood: FrogMood) {
        for offset in stride(from: 0.0, to: 30, by: 0.37) {
            let tap = Self.start + offset
            let timing = FrogTiming(mood: mood, seed: 9, tap: tap)
            let eyes = stride(from: 0.0, to: 1.9, by: 0.01).map { timing.pose(at: tap + $0).eyes }
            let answer: FrogEyes = mood == .asleep ? .half : .closed
            #expect(zip([timing.rest.eyes] + eyes, eyes).count { $0 != answer && $1 == answer } == 1)
        }
    }

    @Test(arguments: FrogMood.allCases) func aRestingFrogAsksForOnePictureOnly(mood: FrogMood) {
        let timing = FrogTiming(mood: mood, seed: 1)
        let date = Date(timeIntervalSinceReferenceDate: Self.start)
        let still = FrogSchedule(motion: timing, isStill: true)
        #expect(Array(still.entries(from: date, mode: .normal)) == [date])
        let moving = FrogSchedule(motion: timing, isStill: false)
        #expect(Array(moving.entries(from: date, mode: .lowFrequency)) == [date])
        let entries = Array(moving.entries(from: date, mode: .normal).prefix(200))
        #expect(entries.count == 200)
        #expect(zip(entries, entries.dropFirst()).allSatisfy { $0 < $1 })
        #expect(timing.rest.finger == 0 && timing.rest.breath == 0)
    }

    @Test func theWaitingFrogDrumsTwiceAndPauses() {
        let timing = WaitingTiming(seed: 3)
        let poses = poses(timing, seconds: 60)
        #expect(poses.contains { $0.pose.isDrumming })
        #expect(poses.contains { $0.pose.eyes == .closed })
        #expect(poses.allSatisfy { $0.pose.fingers.allSatisfy((0...1).contains) })
        let round = (Self.start / WaitingTiming.round).rounded(.up) * WaitingTiming.round
        let firstFinger = stride(from: 0.0, to: WaitingTiming.round, by: 0.01).map {
            timing.pose(at: round + $0).fingers[0]
        }
        #expect(zip(firstFinger, firstFinger.dropFirst()).count { $0 == 0 && $1 > 0 } == 2)
        let pause = stride(from: WaitingTiming.drumming + 0.01, to: WaitingTiming.round - 0.01, by: 0.01)
        #expect(pause.allSatisfy { !timing.pose(at: round + $0).isDrumming })
    }
}
