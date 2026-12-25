import SwiftUI

/// Asks for a new picture only when the pose changes. Between two movements nothing runs at all.
struct FrogSchedule<Motion: FrogMotion>: TimelineSchedule {
    let motion: Motion
    let isStill: Bool

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> UnfoldFirstSequence<Date> {
        let motion = motion
        let isStill = isStill || mode == .lowFrequency
        return sequence(first: startDate) { date in
            guard !isStill else { return nil }
            let next = motion.nextChange(after: date.timeIntervalSinceReferenceDate)
            return Date(timeIntervalSinceReferenceDate: next)
        }
    }
}
