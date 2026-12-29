import Foundation
import Testing
import WeatherFrogKit

struct RoadTimesTests {
    private let format = WeatherFormat(locale: Locale(identifier: "en_GB"))

    /// The normal drive takes 4 h 55 min, and now is 29 December, 17:20.
    private func times(_ leaving: String) throws -> RoadTimes {
        let leaving = try Date(leaving, strategy: .iso8601)
        return RoadTimes(
            try #require(RoadSamples.drive(leaving: leaving)), now: RoadSamples.now, format: format)
    }

    @Test func theDaysAreNamed() throws {
        #expect(try times("2026-12-30T08:00:00+01:00").leaving == "Tomorrow 08:00")
        #expect(try times("2026-12-30T08:00:00+01:00").arriving == "12:55")
        #expect(try times("2026-12-29T18:00:00+01:00").leaving == "Today 18:00")
        #expect(try times("2026-12-31T08:00:00+01:00").leaving.hasSuffix(" 08:00"))
        #expect(try !times("2026-12-31T08:00:00+01:00").leaving.contains("31"))
        // A week later the weekday alone would be today.
        #expect(try times("2027-01-05T08:00:00+01:00").leaving.contains("5"))
    }

    @Test func arrivingOnAnotherDayNamesIt() throws {
        #expect(try times("2026-12-29T22:00:00+01:00").arriving == "Tomorrow 02:55")
        // Exactly at midnight, as it is written.
        #expect(try times("2026-12-29T19:05:00+01:00").arriving == "Tomorrow 00:00")
    }

    @Test func aTimeAndItsDayAreRoundedTogether() throws {
        #expect(try times("2026-12-29T23:58:00+01:00").leaving == "Tomorrow 00:00")
        let date = try Date("2026-12-30T08:03:00+01:00", strategy: .iso8601)
        #expect(RoadTimes.roughly(date) == (try Date("2026-12-30T08:05:00+01:00", strategy: .iso8601)))
    }
}
