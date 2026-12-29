import SwiftUI

/// Now, and then whenever the clock of the app goes on to another minute.
struct Minutes: TimelineSchedule {
    private static let length: TimeInterval = 60

    /// How far that clock is ahead of the real one.
    var offset = AppClock.offset

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> UnfoldFirstSequence<Date> {
        sequence(first: startDate) { date in
            // A little more, or a minute that was rounded down would come again for ever.
            let shown = date.timeIntervalSince1970 + offset + 0.001
            return Date(timeIntervalSince1970: ((shown / Self.length).rounded(.down) + 1) * Self.length - offset)
        }
    }
}
