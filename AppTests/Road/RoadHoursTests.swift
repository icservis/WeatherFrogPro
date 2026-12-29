import Foundation
import Testing

struct RoadHoursTests {
    private let prague = TimeZone(identifier: "Europe/Prague") ?? .gmt

    private func date(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

    @Test func aUsualDayGoesFromFiveToTwentyOne() throws {
        let hours = RoadHours(showing: try date("2026-12-30T08:00:00+01:00"), in: prague)
        #expect(hours.marks.map(\.hour) == [5, 7, 9, 11, 13, 15, 17, 19, 21])
        #expect(hours.marks.map(\.share) == (0...8).map { Double($0) / 8 })
        // As drawn: one and a half of eight.
        #expect(hours.share(of: try date("2026-12-30T08:00:00+01:00")) == 1.5 / 8)
        #expect(hours.dates.upperBound == (try date("2026-12-30T21:00:00+01:00")))
    }

    @Test(arguments: [
        ("2026-12-30T04:55:00+01:00", 0), ("2026-12-30T05:00:00+01:00", 5), ("2026-12-30T21:00:00+01:00", 5),
        ("2026-12-30T21:05:00+01:00", 8), ("2026-12-30T00:00:00+01:00", 0), ("2026-12-30T23:55:00+01:00", 8),
    ])
    func aTimeInTheNightShiftsThem(_ text: String, _ first: Int) throws {
        let hours = RoadHours(showing: try date(text), in: prague)
        #expect(hours.marks.first?.hour == first && hours.marks.last?.hour == first + 16)
        #expect(hours.dates.contains(try date(text)))
    }

    @Test func theyStayAsLongAsTheyHoldTheTime() throws {
        let night = RoadHours(showing: try date("2026-12-30T03:00:00+01:00"), in: prague)
        #expect(night.showing(try date("2026-12-30T10:00:00+01:00")) == night)
        let late = night.showing(try date("2026-12-30T22:00:00+01:00"))
        #expect(late.marks.first?.hour == 8)
        // The last moment of the day is the first of the next.
        #expect(late.showing(try date("2026-12-31T00:00:00+01:00")) == late)
        #expect(late.showing(try date("2026-12-31T08:00:00+01:00")).marks.first?.hour == 5)
    }

    @Test func aFingerChoosesQuartersAndNothingThatIsOver() throws {
        let now = try date("2026-12-30T10:55:00+01:00"), last = try date("2027-01-08T10:00:00+01:00")
        let hours = RoadHours(showing: now, in: prague), leaving = now...last
        #expect(hours.date(at: 0, within: leaving) == now)
        #expect(hours.date(at: 0.5, within: leaving) == (try date("2026-12-30T13:00:00+01:00")))
        #expect(hours.date(at: 0.507, within: leaving) == (try date("2026-12-30T13:00:00+01:00")))
        #expect(hours.date(at: 0.51, within: leaving) == (try date("2026-12-30T13:15:00+01:00")))
        #expect(hours.date(at: 7, within: leaving) == (try date("2026-12-30T21:00:00+01:00")))
        let open = try #require(hours.open(within: leaving))
        #expect(abs(open.lowerBound - (5 + 55.0 / 60) / 16) < 0.0001 && open.upperBound == 1)
        let tomorrow = RoadHours(showing: try date("2026-12-31T08:00:00+01:00"), in: prague)
        #expect(tomorrow.open(within: leaving) == 0...1)
        #expect(RoadHours(showing: try date("2026-12-29T08:00:00+01:00"), in: prague).open(within: leaving) == nil)
    }

    @Test func aStepLeadsToTheNextQuarter() throws {
        let now = try date("2026-12-30T10:55:00+01:00"), leaving = now...now.addingTimeInterval(86400)
        let hours = RoadHours(showing: now, in: prague)
        let next = hours.date(1, stepsFrom: now, within: leaving)
        #expect(next == (try date("2026-12-30T11:00:00+01:00")))
        #expect(hours.date(1, stepsFrom: next, within: leaving) == (try date("2026-12-30T11:15:00+01:00")))
        #expect(hours.date(-1, stepsFrom: next, within: leaving) == now)
        // Beyond the hours that are shown.
        #expect(hours.date(1, stepsFrom: try date("2026-12-30T21:00:00+01:00"), within: leaving)
            == (try date("2026-12-30T21:15:00+01:00")))
    }

    @Test func aDayWith23Hours() throws {
        let hours = RoadHours(showing: try date("2026-03-29T01:00:00+01:00"), in: prague)
        // There is no two o'clock, and one hour less passes until four in the afternoon.
        #expect(hours.marks.map(\.hour) == [0, 4, 6, 8, 10, 12, 14, 16])
        #expect(hours.marks.last?.share == 1)
        #expect(abs((hours.marks.first { $0.hour == 4 }?.share ?? 0) - 3.0 / 15) < 0.0001)
        #expect(hours.dates.upperBound == (try date("2026-03-29T16:00:00+02:00")))
        try turnsBack(hours)
    }

    @Test func aDayWith25Hours() throws {
        let hours = RoadHours(showing: try date("2026-10-25T01:00:00+02:00"), in: prague)
        #expect(hours.marks.map(\.hour) == [0, 2, 4, 6, 8, 10, 12, 14, 16])
        #expect(abs(hours.marks[2].share - 5.0 / 17) < 0.0001)
        #expect(hours.dates.upperBound == (try date("2026-10-25T16:00:00+01:00")))
        try turnsBack(hours)
        #expect(RoadHours(showing: try date("2026-10-25T08:00:00+01:00"), in: prague).marks[1].share == 1.0 / 8)
    }

    /// Every quarter of an hour has a place, and that place means it.
    private func turnsBack(_ hours: RoadHours) throws {
        for date in stride(from: hours.dates.lowerBound, through: hours.dates.upperBound, by: 15 * 60) {
            #expect(hours.date(at: hours.share(of: date), within: hours.dates) == date)
        }
    }

    @Test func theClockIsThatOfTheStart() throws {
        let kathmandu = try #require(TimeZone(identifier: "Asia/Kathmandu"))
        let hours = RoadHours(showing: try date("2026-12-30T08:00:00+05:45"), in: kathmandu)
        #expect(hours.dates.lowerBound == (try date("2026-12-30T05:00:00+05:45")))
        #expect(hours.share(of: try date("2026-12-30T08:00:00+05:45")) == 1.5 / 8)
    }
}
