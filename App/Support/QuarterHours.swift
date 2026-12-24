import SwiftUI

/// Now, and then every quarter of an hour, which includes the start of each hour in every time zone:
/// some lie half an hour or 45 minutes beside the others.
struct QuarterHours: TimelineSchedule {
    private static let length: TimeInterval = 15 * 60

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> UnfoldFirstSequence<Date> {
        sequence(first: startDate) { date in
            Date(timeIntervalSince1970: ((date.timeIntervalSince1970 / Self.length).rounded(.down) + 1) * Self.length)
        }
    }
}
