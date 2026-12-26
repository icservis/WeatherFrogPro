import Foundation
import Testing

struct DateNamesTests {
    private let prague = TimeZone(identifier: "Europe/Prague")!

    private func midnight(_ day: String) throws -> Date {
        try Date("\(day)T00:00:00Z", strategy: .iso8601).addingTimeInterval(-2 * 3600)
    }

    @Test func onlyTheDayAfterTodayIsTomorrow() throws {
        // Friday, 19:30 in Prague.
        let now = try Date("2026-06-12T17:30:00Z", strategy: .iso8601)
        let tomorrow = DayName.following(try midnight("2026-06-13"), now: now, timeZone: prague)
        let sunday = DayName.following(try midnight("2026-06-14"), now: now, timeZone: prague)
        #expect(tomorrow == "Tomorrow")
        #expect(sunday == WeekdayName.text(try midnight("2026-06-14"), timeZone: prague))
        #expect(sunday != tomorrow)
    }
}
