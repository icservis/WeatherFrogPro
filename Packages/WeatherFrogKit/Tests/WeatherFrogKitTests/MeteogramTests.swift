import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct MeteogramTests {
    private func close(_ a: Double, _ b: Double, _ tolerance: Double = 1e-9) -> Bool { abs(a - b) < tolerance }

    private func chart(
        _ hours: [HourForecast], days: [DayForecast] = [], zone: TestZone, now: Date,
        unit: TemperatureUnit = .celsius, rain: RainUnit = .millimeters
    ) throws -> Meteogram {
        try #require(Meteogram(
            hours: hours, days: days, timeZone: zone.timeZone, now: now, unit: unit, rainUnit: rain))
    }

    private func chart(temperatures: [Double], unit: TemperatureUnit = .celsius) throws -> Meteogram {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 10, 9)
        let hours = madeHours(from: start, count: temperatures.count) {
            madeHour($1, temperature: temperatures[$0])
        }
        return try chart(hours, zone: zone, now: start, unit: unit)
    }

    // MARK: Window

    @Test func seventyTwoHoursFromTheRunningHour() throws {
        let zone = try TestZone("Europe/Prague")
        let hours = madeHours(from: try zone.at(6, 10, 7), count: 231) { madeHour($1, symbol: "h\($0)") }
        let meteogram = try chart(hours, zone: zone, now: try zone.at(6, 10, 9, 30))
        #expect(meteogram.start == (try zone.at(6, 10, 9)))
        #expect(meteogram.end == (try zone.at(6, 13, 9)))
        #expect(meteogram.points.count == 72)
        #expect(meteogram.points.first?.date == meteogram.start)
        #expect(meteogram.points.first?.hour.symbolName == "h2")
        #expect(meteogram.marks.count == 12)
        #expect(meteogram.marks.first?.date == (try zone.at(6, 10, 12)))
        #expect(meteogram.marks.first?.symbolName == "h5")
        #expect(meteogram.marks.last?.date == (try zone.at(6, 13, 6)))
        #expect(meteogram.midnights == [try zone.at(6, 11), try zone.at(6, 12), try zone.at(6, 13)])
    }

    @Test(arguments: [
        (3, 29, [(28, 12), (28, 18), (29, 0), (29, 6), (29, 12)]),
        (10, 25, [(24, 12), (24, 18), (25, 0), (25, 6), (25, 12)]),
    ])
    func marksKeepLocalHoursWhenClocksChange(month: Int, day: Int, expected: [(Int, Int)]) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(month, day - 1, 12)
        let meteogram = try chart(madeHours(from: now, count: 100), zone: zone, now: now)
        #expect(Array(meteogram.marks.prefix(5).map(\.date)) == (try expected.map { try zone.at(month, $0.0, $0.1) }))
        #expect(meteogram.marks.allSatisfy { zone.clock($0.date).isMultiple(of: 6) })
        #expect(meteogram.midnights.prefix(2) == [try zone.at(month, day), try zone.at(month, day + 1)])
    }

    @Test(arguments: [("Asia/Kolkata", 30), ("Asia/Kathmandu", 45)])
    func marksSitAtTheHourStartInOffsetZones(identifier: String, minute: Int) throws {
        let zone = try TestZone(identifier)
        let start = try zone.at(6, 10, 22, minute)
        let meteogram = try chart(madeHours(from: start, count: 10), zone: zone, now: try zone.at(6, 10, 23))
        #expect(meteogram.start == start)
        #expect(meteogram.marks.map(\.date) == [try zone.at(6, 11, 0, minute), try zone.at(6, 11, 6, minute)])
        // The day changes in the middle of an hour.
        #expect(meteogram.midnights == [try zone.at(6, 11)])
    }

    @Test func gapsBreakTheLineAndDoublesAreDropped() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 10, 9)
        var hours = madeHours(from: start, count: 8) { madeHour($1, temperature: Double($0)) }
        hours.removeSubrange(3...4)
        hours.reverse()
        hours.append(madeHour(start, temperature: 30)) // A double: the one given first wins.
        let meteogram = try chart(hours, zone: zone, now: start)
        #expect(meteogram.points.map(\.hour.temperature) == [0, 1, 2, 5, 6, 7])
        #expect(meteogram.points.map(\.segment) == [0, 0, 0, 1, 1, 1])
        #expect(meteogram.end == (try zone.at(6, 10, 17)))
        #expect(meteogram.point(at: try zone.at(6, 10, 10, 59))?.date == (try zone.at(6, 10, 10)))
        #expect(meteogram.point(at: try zone.at(6, 10, 12, 30)) == nil)
        #expect(meteogram.point(at: try zone.at(6, 9))?.date == start)
        #expect(meteogram.point(at: try zone.at(6, 11))?.date == (try zone.at(6, 10, 16)))
        #expect(meteogram.point(at: meteogram.end)?.date == (try zone.at(6, 10, 16)))
    }

    @Test func missingHoursDoNotStretchTheWindow() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 10, 9)
        var hours = madeHours(from: start, count: 100)
        hours.removeSubrange(60..<80)
        let meteogram = try chart(hours, zone: zone, now: start)
        #expect(meteogram.points.count == 60)
        #expect(meteogram.end == (try zone.at(6, 13, 9)))
    }

    @Test(arguments: [0, 1])
    func fewerThanTwoUsableHoursMakeNoChart(count: Int) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 10, 9)
        // Two hours that are over do not count.
        let hours = madeHours(from: try zone.at(6, 10, 7), count: 2) + madeHours(from: now, count: count)
        #expect(Meteogram(
            hours: hours, days: [], timeZone: zone.timeZone, now: now,
            unit: .celsius, rainUnit: .millimeters) == nil)
    }

    // MARK: Temperature

    @Test(arguments: [
        (TemperatureUnit.celsius, [10.0, 10, 10], [8, 9, 10, 11, 12]),
        (.celsius, [10.1, 10.4], [8, 9, 10, 11, 12, 13]),
        (.celsius, [-7.0, 3], [-10, -5, 0, 5]),
        (.celsius, [-0.3, 0.2], [-3, -2, -1, 0, 1, 2]),
        (.celsius, [-20.0, 35], [-20, 0, 20, 40]),
        (.fahrenheit, [10.0, 20], [50, 55, 60, 65, 70]),
        (.fahrenheit, [0.0, 0], [28, 30, 32, 34, 36]),
    ])
    func ticksAreRoundAndCoverEverything(unit: TemperatureUnit, temperatures: [Double], values: [Int]) throws {
        let meteogram = try chart(temperatures: temperatures, unit: unit)
        let ticks = meteogram.temperatureTicks
        #expect(ticks.map(\.value) == values)
        #expect((3...6).contains(ticks.count))
        #expect(close(ticks.first?.position ?? 0, 0.36))
        #expect(close(ticks.last?.position ?? 0, 1))
        #expect(meteogram.points.allSatisfy { Meteogram.temperatureBand.contains($0.position) })
        // Every point lies where the tick scale puts its value.
        let low = Double(try #require(ticks.first).value)
        let high = Double(try #require(ticks.last).value)
        for point in meteogram.points {
            let value = unit.value(celsius: point.hour.temperature)
            #expect(value >= low && value <= high)
            #expect(close(point.position, 0.36 + 0.64 * (value - low) / (high - low)))
        }
    }

    // MARK: Rain

    private func rainy(_ amounts: [Double], rain: RainUnit = .millimeters) throws -> Meteogram {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 10, 9)
        let hours = madeHours(from: start, count: amounts.count) {
            madeHour($1, kind: amounts[$0] > 0 ? .rain : .none, chance: 0.6, amount: amounts[$0])
        }
        return try chart(hours, zone: zone, now: start, rain: rain)
    }

    @Test func drizzleStaysVisible() throws {
        let meteogram = try rainy([0, 0.1, 10])
        #expect(meteogram.bars.map(\.amount) == [0.1, 10])
        let drizzle = try #require(meteogram.bars.first)
        #expect(drizzle.height >= 0.02)
        #expect(close(drizzle.height, 0.26 * log(1.5) / log(51)))
        #expect(close(meteogram.bars.last?.height ?? 0, 0.26))
        #expect(drizzle.start == meteogram.points[1].date)
        #expect(drizzle.end == meteogram.points[2].date)
        #expect(drizzle.chance == 0.6)
        #expect(drizzle.kind == .rain)
    }

    @Test func aDownpourRaisesTheTop() throws {
        let meteogram = try rainy([60, 10])
        #expect(close(meteogram.bars[0].height, 0.26))
        #expect(close(meteogram.bars[1].height, 0.26 * log(51) / log(301)))
        #expect(meteogram.rainTicks.map(\.value) == [1, 5, 20, 50])
    }

    @Test(arguments: [
        (RainUnit.millimeters, 2.0, [1.0, 5]),
        (.millimeters, 120, [1, 5, 20, 50, 100]),
        (.inches, 2, [0.05, 0.2]),
        (.inches, 60, [0.05, 0.2, 0.5, 1, 2]),
    ])
    func rainTicksFitTheBand(unit: RainUnit, amount: Double, values: [Double]) throws {
        let meteogram = try rainy([amount, 0], rain: unit)
        #expect(meteogram.rainTicks.map(\.value) == values)
        let top = max(10, amount)
        let perUnit = unit == .inches ? 25.4 : 1
        for tick in meteogram.rainTicks {
            #expect(close(tick.position, 0.26 * log(1 + tick.value * perUnit / 0.2) / log(1 + top / 0.2)))
        }
    }

    // MARK: Nights

    @Test func nightsRunFromSunsetToSunriseAndAreCutAtBothEdges() throws {
        let zone = try TestZone("Europe/Prague")
        let days = try (10...13).map {
            madeDay(try zone.at(6, $0), sunrise: try zone.at(6, $0, 5), sunset: try zone.at(6, $0, 21))
        }
        // The hours claim daylight all the time, so only the sun times can make a night.
        let now = try zone.at(6, 10, 2)
        let meteogram = try chart(madeHours(from: now, count: 72), days: days, zone: zone, now: now)
        #expect(meteogram.nights == [
            DateInterval(start: now, end: try zone.at(6, 10, 5)),
            DateInterval(start: try zone.at(6, 10, 21), end: try zone.at(6, 11, 5)),
            DateInterval(start: try zone.at(6, 11, 21), end: try zone.at(6, 12, 5)),
            DateInterval(start: try zone.at(6, 12, 21), end: try zone.at(6, 13, 2)),
        ])
    }

    @Test(arguments: [true, false])
    func polarDaysUseTheHours(isDark: Bool) throws {
        let zone = try TestZone("Arctic/Longyearbyen")
        let now = try zone.at(6, 10, 12)
        let hours = madeHours(from: now, count: 48) { madeHour($1, daylight: !isDark) }
        let days = try (10...12).map { madeDay(try zone.at(6, $0)) }
        let meteogram = try chart(hours, days: days, zone: zone, now: now)
        #expect(meteogram.nights == (isDark ? [DateInterval(start: now, end: meteogram.end)] : []))
    }

    @Test func aSunriseWithoutSunsetFallsBackToTheHours() throws {
        let zone = try TestZone("Arctic/Longyearbyen")
        let now = try zone.at(4, 18, 20)
        let hours = madeHours(from: now, count: 8) { madeHour($1, daylight: $0 != 2 && $0 != 3) }
        let days = [madeDay(try zone.at(4, 18), sunrise: try zone.at(4, 18, 1)), madeDay(try zone.at(4, 19))]
        let meteogram = try chart(hours, days: days, zone: zone, now: now)
        #expect(meteogram.nights == [DateInterval(start: try zone.at(4, 18, 22), end: try zone.at(4, 19))])
    }

    @Test func aDayWithoutEntryJoinsTheSunsetBeforeIt() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 10, 18)
        let dawn = try zone.at(6, 11, 3)
        let hours = madeHours(from: now, count: 12) { madeHour($1, daylight: $1 >= dawn) }
        let days = [madeDay(try zone.at(6, 10), sunrise: try zone.at(6, 10, 5), sunset: try zone.at(6, 10, 21))]
        let meteogram = try chart(hours, days: days, zone: zone, now: now)
        #expect(meteogram.nights == [DateInterval(start: try zone.at(6, 10, 21), end: try zone.at(6, 11, 3))])
    }

    @Test func aSunsetAfterMidnightGivesAShortNight() throws {
        let zone = try TestZone("Arctic/Longyearbyen")
        let now = try zone.at(4, 18)
        let days = [madeDay(now, sunrise: try zone.at(4, 18, 2), sunset: try zone.at(4, 18, 0, 20))]
        let meteogram = try chart(madeHours(from: now, count: 24), days: days, zone: zone, now: now)
        #expect(meteogram.nights == [DateInterval(start: try zone.at(4, 18, 0, 20), end: try zone.at(4, 18, 2))])
    }
}
