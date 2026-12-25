import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct DayComparisonTests {
    private let zone: TestZone

    init() throws {
        zone = try TestZone("Europe/Prague")
    }

    private func comparison(
        _ high: Double, after previous: Double, on day: Int = 14, unit: TemperatureUnit = .celsius
    ) throws -> DayComparison? {
        let days = [dayWithHigh(try zone.at(6, day - 1), previous), dayWithHigh(try zone.at(6, day), high)]
        return DayComparison(day: days[1], days: days, timeZone: zone.timeZone, unit: unit)
    }

    @Test func byTheHighsAsShown() throws {
        // 20 and 18 on screen, though only 1.2 apart.
        #expect(try comparison(19.6, after: 18.4)?.change == .warmer(2))
        #expect(try comparison(18.4, after: 19.6)?.change == .colder(2))
        #expect(try comparison(18.4, after: 17.6)?.change == .same)
        // 10 °C is 50 °F and 10.4 °C is 51 °F, while both show 10 in Celsius.
        #expect(try comparison(10.4, after: 10)?.change == .same)
        #expect(try comparison(10.4, after: 10, unit: .fahrenheit)?.change == .warmer(1))
    }

    @Test func onlyAgainstTheDayBefore() throws {
        let days = [dayWithHigh(try zone.at(6, 10), 10), dayWithHigh(try zone.at(6, 12), 20)]
        #expect(DayComparison(day: days[1], days: days, timeZone: zone.timeZone, unit: .celsius) == nil)
        #expect(DayComparison(day: days[0], days: [], timeZone: zone.timeZone, unit: .celsius) == nil)
        #expect(try comparison(.nan, after: 3) == nil)
    }

    @Test(arguments: [3, 10])
    func acrossTheClockChange(month: Int) throws {
        let day = month == 3 ? 29 : 25
        let days = [dayWithHigh(try zone.at(month, day), 5), dayWithHigh(try zone.at(month, day + 1), 8)]
        #expect(DayComparison(day: days[1], days: days, timeZone: zone.timeZone, unit: .celsius)?.change == .warmer(3))
    }

    /// Egypt's clocks skip the midnight that begins 24 April, so that day begins at 01:00.
    @Test func theDayComparedWithStartsWhereItStarts() throws {
        let cairo = try TestZone("Africa/Cairo")
        let days = [dayWithHigh(try cairo.at(4, 23), 20), dayWithHigh(try cairo.at(4, 24), 23)]
        let result = DayComparison(day: days[1], days: days, timeZone: cairo.timeZone, unit: .celsius)
        #expect(result?.previous == days[0].date)
    }

    /// The 14th of June 2026 is a Sunday, so the day before the given one is named.
    @Test(arguments: [
        (15, "Sunday", "v neděli"), (16, "Monday", "v pondělí"), (17, "Tuesday", "v úterý"),
        (18, "Wednesday", "ve středu"), (19, "Thursday", "ve čtvrtek"), (20, "Friday", "v pátek"),
        (21, "Saturday", "v sobotu"),
    ])
    func texts(day: Int, english: String, czech: String) throws {
        let now = try zone.at(6, 10, 12)
        let warmer = try #require(try comparison(13, after: 10, on: day))
        let colder = try #require(try comparison(8, after: 10, on: day))
        let same = try #require(try comparison(10, after: 10, on: day))
        #expect(warmer.text(format("en_GB"), now: now) == "3° warmer than \(english)")
        #expect(colder.text(format("en_GB"), now: now) == "2° colder than \(english)")
        #expect(same.text(format("en_GB"), now: now) == "The same as \(english)")
        #expect(warmer.text(format("cs_CZ"), now: now) == "O 3° tepleji než \(czech)")
        #expect(colder.text(format("cs_CZ"), now: now) == "O 2° chladněji než \(czech)")
        #expect(same.text(format("cs_CZ"), now: now) == "Stejně jako \(czech)")
    }

    @Test func againstToday() throws {
        let now = try zone.at(6, 13, 23, 59)
        let warmer = try #require(try comparison(13, after: 10))
        let colder = try #require(try comparison(8, after: 10))
        let same = try #require(try comparison(10, after: 10))
        #expect(warmer.text(format("en_GB"), now: now) == "3° warmer than today")
        #expect(colder.text(format("en_GB"), now: now) == "2° colder than today")
        #expect(same.text(format("en_GB"), now: now) == "The same as today")
        #expect(warmer.text(format("cs_CZ"), now: now) == "O 3° tepleji než dnes")
        #expect(colder.text(format("cs_CZ"), now: now) == "O 2° chladněji než dnes")
        #expect(same.text(format("cs_CZ"), now: now) == "Stejně jako dnes")
    }
}
