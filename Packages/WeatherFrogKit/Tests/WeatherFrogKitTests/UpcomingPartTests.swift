import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct UpcomingPartTests {
    private let zone: TestZone

    init() throws {
        zone = try TestZone("Europe/Prague")
    }

    private func next(_ hours: [HourForecast], now: Date) -> [String] {
        UpcomingPart.next(hours: hours, timeZone: zone.timeZone, now: now).map {
            "\(LocalHours.calendar(zone.timeZone).component(.day, from: $0.day)) \($0.part.name.rawValue)"
        }
    }

    @Test(arguments: [
        (2, ["10 morning", "10 day", "10 evening"]), (9, ["10 morning", "10 day", "10 evening"]),
        (10, ["10 day", "10 evening", "11 morning"]), (19, ["10 evening", "11 morning", "11 day"]),
        (23, ["10 evening", "11 morning", "11 day"]),
    ])
    func theNextThree(hour: Int, expected: [String]) throws {
        let hours = madeHours(from: try zone.at(6, 10), count: 72)
        #expect(next(hours, now: try zone.at(6, 10, hour, 30)) == expected)
    }

    /// 29 March has 23 hours and 25 October has 25.
    @Test(arguments: [(3, 28, 29, 30), (10, 24, 25, 26)])
    func everyDayStartsAtMidnightAcrossAClockChange(month: Int, first: Int, second: Int, third: Int) throws {
        let now = try zone.at(month, first, 19)
        let parts = UpcomingPart.next(
            7, hours: madeHours(from: now, count: 72), timeZone: zone.timeZone, now: now)
        let one = try zone.at(month, first)
        let two = try zone.at(month, second)
        let three = try zone.at(month, third)
        #expect(parts.map(\.day) == [one, two, two, two, three, three, three])
        #expect(Set(parts.map(\.id)).count == 7)
    }

    @Test func aMissingDayIsSkipped() throws {
        let hours = madeHours(from: try zone.at(6, 10, 18), count: 6)
            + madeHours(from: try zone.at(6, 12, 6), count: 24)
        #expect(next(hours, now: try zone.at(6, 10, 19)) == ["10 evening", "12 morning", "12 day"])
    }

    @Test func fewerWhenTheDataEnds() throws {
        let now = try zone.at(6, 10, 19)
        #expect(next(madeHours(from: now, count: 2), now: now) == ["10 evening"])
        #expect(next([], now: now).isEmpty)
    }
}
