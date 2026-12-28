import Foundation
import Testing
import WeatherFrogKit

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

    /// "17" under an hour that begins at 17:30 would be half an hour off.
    @Test(arguments: [
        ("Asia/Kolkata", "en_GB", "17:30"), ("Asia/Kolkata", "cs_CZ", "17:30"), ("Asia/Kolkata", "en_US", "5:30"),
        ("Asia/Kathmandu", "en_GB", "17:45"), ("Asia/Kathmandu", "cs_CZ", "17:45"),
        ("Asia/Kathmandu", "en_US", "5:45"), ("Europe/Prague", "en_GB", "14"), ("Europe/Prague", "cs_CZ", "14"),
        ("Europe/Prague", "en_US", "2 PM"),
    ])
    func anHourHasItsMinutesWhereItNeedsThem(zone: String, locale: String, name: String) throws {
        let text = HourName.text(
            try Date("2026-06-12T12:00:00Z", strategy: .iso8601), timeZone: try #require(TimeZone(identifier: zone)),
            locale: Locale(identifier: locale))
        #expect(text.replacing("\u{202f}", with: " ") == name)
    }
}
