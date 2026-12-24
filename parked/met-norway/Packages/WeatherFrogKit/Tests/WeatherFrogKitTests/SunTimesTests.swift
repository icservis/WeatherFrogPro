import Foundation
import Testing
@testable import WeatherFrogKit

private func date(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
}

@Suite struct SunTimesTests {
    @Test func readsAnOrdinaryDay() throws {
        let sun = try SunTimes(data: Fixtures.data("sun-prague.json"))
        #expect(sun.coordinate == Coordinate(latitude: 50.09, longitude: 14.42))
        #expect(sun.sunrise == (try date("2026-12-24T06:59:00Z")))
        #expect(sun.sunset == (try date("2026-12-24T15:03:00Z")))
        #expect(sun.sunriseAzimuth == 127.03)
        #expect(sun.sunsetAzimuth == 232.99)
        #expect(sun.solarNoon.time == (try date("2026-12-24T11:01:00Z")))
        #expect(sun.solarNoon.discCentreElevation == 16.5)
        #expect(sun.solarMidnight.time == (try date("2026-12-23T23:01:00Z")))
        #expect(sun.interval?.start == (try date("2026-12-23T23:01:00Z")))
        #expect(!sun.isPolarDay)
        #expect(!sun.isPolarNight)
    }

    @Test func readsPolarNight() throws {
        let sun = try SunTimes(data: Fixtures.data("sun-longyearbyen.json"))
        #expect(sun.sunrise == nil)
        #expect(sun.sunset == nil)
        #expect(sun.sunriseAzimuth == nil)
        #expect(sun.isPolarNight)
        #expect(!sun.isPolarDay)
        #expect(sun.solarMidnight.time == (try date("2026-12-23T22:56:00Z")))
    }

    /// There is no summer fixture, so the polar night one is edited.
    @Test func derivesPolarDayFromTheVisibleFlags() throws {
        let text = String(decoding: try Fixtures.data("sun-longyearbyen.json"), as: UTF8.self)
            .replacingOccurrences(of: "\"visible\":false", with: "\"visible\":true")
        let sun = try SunTimes(data: Data(text.utf8))
        #expect(sun.isPolarDay)
        #expect(!sun.isPolarNight)
    }

    @Test(arguments: [
        ("2026-12-24T07:59+01:00", "2026-12-24T06:59:00Z"),
        ("2026-12-24T07:59-05:30", "2026-12-24T13:29:00Z"),
        ("2026-12-24T07:59Z", "2026-12-24T07:59:00Z"),
        ("2026-12-24T07:59:30Z", "2026-12-24T07:59:30Z"),
    ])
    func parsesMETTimes(text: String, expected: String) throws {
        #expect(METDate.parse(text) == (try date(expected)))
    }

    @Test(arguments: ["", "soon", "2026-12-24", "2026-12-24T07:59"])
    func rejectsOtherText(text: String) {
        #expect(METDate.parse(text) == nil)
    }

    @Test func dayAndOffsetFollowTheGivenTimeZone() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let lateEvening = try date("2026-12-24T23:30:00Z")
        #expect(CalendarDay(lateEvening, in: zone).text == "2026-12-25")
        #expect(UTCOffset(zone, at: lateEvening).text == "+01:00")
        #expect(UTCOffset(zone, at: try date("2026-07-01T12:00:00Z")).text == "+02:00")
    }

    @Test func rejectsImpossibleDaysAndOffsets() {
        #expect(CalendarDay(year: 2026, month: 2, day: 29) == nil)
        #expect(CalendarDay(year: 2028, month: 2, day: 29) != nil)
        #expect(UTCOffset(minutes: 14 * 60) != nil)
        #expect(UTCOffset(minutes: -12 * 60) != nil)
        #expect(UTCOffset(minutes: 14 * 60 + 1) == nil)
        #expect(UTCOffset(minutes: -12 * 60 - 1) == nil)
    }
}
