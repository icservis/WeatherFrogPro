import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct DayPartTests {
    /// A whole day whose temperature is the local hour index.
    private func wholeDay(_ zone: TestZone) throws -> [HourForecast] {
        madeHours(from: try zone.at(6, 10), count: 24) { madeHour($1, temperature: Double($0)) }
    }

    @Test func normalDayHasThreePartsWithTheMiddleHour() throws {
        let zone = try TestZone("Europe/Prague")
        let hours = madeHours(from: try zone.at(6, 10), count: 24) { index, date in
            madeHour(date, temperature: Double(index), symbol: "h\(index)")
        }
        let parts = DayPart.parts(
            of: try zone.at(6, 10, 15), hours: hours, timeZone: zone.timeZone, now: try zone.at(6, 9, 12))
        #expect(parts.map(\.name) == [.morning, .day, .evening])
        #expect(parts.map(\.hours) == [4, 8, 6])
        // Index count / 2 of 06..09, 10..17 and 18..23.
        #expect(parts.map(\.temperature) == [8, 14, 21])
        #expect(parts.map(\.symbolName) == ["h8", "h14", "h21"])
        #expect(parts.allSatisfy { $0.precipitation == .none && $0.precipitationChance == 0 })
    }

    @Test(arguments: [
        (9, 30, [DayPart.Name.morning, .day, .evening], [1, 8, 6]),
        (17, 59, [.day, .evening], [1, 6]),
        (23, 30, [.evening], [1]),
    ])
    func overHoursAreLeftOut(hour: Int, minute: Int, names: [DayPart.Name], counts: [Int]) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 10, hour, minute)
        let parts = DayPart.parts(of: now, hours: try wholeDay(zone), timeZone: zone.timeZone, now: now)
        #expect(parts.map(\.name) == names)
        #expect(parts.map(\.hours) == counts)
        let list = DayPart.hours(of: now, in: try wholeDay(zone), timeZone: zone.timeZone, now: now)
        #expect(list.first?.date == (try zone.at(6, 10, hour)))
        #expect(list.count == 24 - hour)
    }

    @Test func anHourIsOverExactlyWhenItEnds() throws {
        let zone = try TestZone("Europe/Prague")
        let list = DayPart.hours(
            of: try zone.at(6, 10), in: try wholeDay(zone), timeZone: zone.timeZone, now: try zone.at(6, 10, 10))
        #expect(list.first?.date == (try zone.at(6, 10, 10)))
    }

    @Test(arguments: [(3, 29, 23), (10, 25, 25)])
    func clockChangeDaysKeepTheirLength(month: Int, day: Int, count: Int) throws {
        let zone = try TestZone("Europe/Prague")
        let hours = madeHours(from: try zone.at(month, day - 1, 12), count: 48)
        let now = try zone.at(month, day - 1, 12)
        let list = DayPart.hours(of: try zone.at(month, day, 12), in: hours, timeZone: zone.timeZone, now: now)
        #expect(list.count == count)
        #expect(list.first?.date == (try zone.at(month, day)))
        #expect(list.last?.date == (try zone.at(month, day, 23)))
        let parts = DayPart.parts(of: try zone.at(month, day, 12), hours: hours, timeZone: zone.timeZone, now: now)
        #expect(parts.map(\.hours) == [4, 8, 6])
    }

    @Test(arguments: [("Asia/Kolkata", 30), ("Asia/Kathmandu", 45)])
    func partHoursFollowTheLocalStartTime(identifier: String, minute: Int) throws {
        let zone = try TestZone(identifier)
        // Starts on the full UTC hour, which is :30 or :45 local.
        let hours = madeHours(from: try zone.at(6, 10, 0, minute), count: 24)
        let parts = DayPart.parts(
            of: try zone.at(6, 10, 12), hours: hours, timeZone: zone.timeZone, now: try zone.at(6, 9))
        #expect(parts.map(\.hours) == [4, 8, 6])
        let list = DayPart.hours(
            of: try zone.at(6, 10, 12), in: hours, timeZone: zone.timeZone, now: try zone.at(6, 10, 9, minute - 1))
        #expect(list.first?.date == (try zone.at(6, 10, 8, minute)))
    }

    private func morning(_ hours: [(chance: Double, amount: Double)]) throws -> DayPart {
        let zone = try TestZone("Europe/Prague")
        let made = madeHours(from: try zone.at(6, 10, 6), count: hours.count) { index, date in
            madeHour(
                date, symbol: "h\(index)", kind: hours[index].amount > 0 ? .rain : .none,
                chance: hours[index].chance, amount: hours[index].amount, snowfall: Double(index))
        }
        return try #require(DayPart.parts(
            of: try zone.at(6, 10), hours: made, timeZone: zone.timeZone, now: try zone.at(6, 9)).first)
    }

    @Test func aWetSpellDecidesTheSymbol() throws {
        let part = try morning([(0.1, 0), (0.5, 3), (0.2, 0), (0.4, 1)])
        #expect(part.symbolName == "h1")
        #expect(part.precipitation == .rain)
        #expect(part.precipitationChance == 0.5)
        #expect(part.precipitationAmount == 4)
        #expect(part.snowfall == 6)
    }

    @Test(arguments: [
        ([(0.4, 2.0), (0.4, 2.0), (0.0, 0.0)], "h0"),
        ([(0.4, 2.0), (0.6, 2.0), (0.0, 0.0)], "h1"),
    ])
    func equalAmountsGoByChanceThenTime(hours: [(Double, Double)], symbol: String) throws {
        #expect(try morning(hours.map { (chance: $0.0, amount: $0.1) }).symbolName == symbol)
    }

    @Test(arguments: [
        // A chance just below the limit, and a high chance without any amount.
        [(0.39, 5.0), (0.0, 0.0), (0.0, 0.0)],
        [(0.9, 0.0), (0.0, 0.0), (0.0, 0.0)],
    ])
    func otherwiseTheMiddleHourDecides(hours: [(Double, Double)]) throws {
        let part = try morning(hours.map { (chance: $0.0, amount: $0.1) })
        #expect(part.symbolName == "h1")
        #expect(part.precipitation == .none)
    }

    @Test func daysStartWithTodayAndNeedSomethingToShow() throws {
        let zone = try TestZone("Europe/Prague")
        let entries = [madeDay(try zone.at(6, 9)), madeDay(try zone.at(6, 10)), madeDay(try zone.at(6, 13))]
        let hours = madeHours(from: try zone.at(6, 10, 22), count: 4)
        let days = ForecastDay.days(
            from: entries, hours: hours, timeZone: zone.timeZone, now: try zone.at(6, 10, 22, 10))
        #expect(days.map(\.date) == [try zone.at(6, 10), try zone.at(6, 11), try zone.at(6, 13)])
        #expect(days.map(\.forecast) == [entries[1], nil, entries[2]])
    }

    @Test func yesterdayDisappearsAfterMidnight() throws {
        let zone = try TestZone("Europe/Prague")
        let entries = [madeDay(try zone.at(6, 10)), madeDay(try zone.at(6, 11))]
        let hours = madeHours(from: try zone.at(6, 10, 20), count: 8)
        func dates(_ now: Date) -> [Date] {
            ForecastDay.days(from: entries, hours: hours, timeZone: zone.timeZone, now: now).map(\.date)
        }
        #expect(dates(try zone.at(6, 10, 23, 59)) == [try zone.at(6, 10), try zone.at(6, 11)])
        #expect(dates(try zone.at(6, 11)) == [try zone.at(6, 11)])
    }
}
