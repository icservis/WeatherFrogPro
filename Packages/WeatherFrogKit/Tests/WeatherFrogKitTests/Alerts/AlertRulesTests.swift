import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct AlertRulesTests {
    private let zone: TestZone
    private let start: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
    }

    /// The only alert when the hour three hours from now is the given one.
    private func alert(_ change: (Date) -> HourForecast) -> WeatherAlert? {
        let hours = madeHours(from: start, count: 24) { $0 == 3 ? change($1) : alertHour($1) }
        let found = WeatherAlert.spells(in: hours, now: start)
        #expect(found.count <= 1)
        return found.first
    }

    @Test(arguments: [
        (0.49, 5, nil, 0), (0.5, 0.49, nil, 0), (0.5, 0.5, .rain, 1), (1, 2.4, .rain, 1), (1, 2.5, .rain, 2),
        (1, 7.4, .rain, 2), (1, 7.5, .heavyRain, 3), (1, 40, .heavyRain, 3),
    ] as [(Double, Double, WeatherAlert.Kind?, Int)])
    func rainThresholds(chance: Double, amount: Double, kind: WeatherAlert.Kind?, level: Int) {
        let found = alert { alertHour($0, condition: .rain, kind: .rain, chance: chance, amount: amount) }
        #expect(found?.kind == kind)
        #expect(found?.level ?? 0 == level)
    }

    @Test(arguments: [(3, .snow, 1), (7.9, .snow, 1), (8, .snow, 2), (16.9, .snow, 2), (17, .heavySnow, 3)]
        as [(Double, WeatherAlert.Kind, Int)])
    func snowThresholds(depth: Double, kind: WeatherAlert.Kind, level: Int) {
        let found = alert {
            alertHour($0, condition: .snow, kind: .snow, chance: 0.5, amount: 0.5, snowfall: depth)
        }
        #expect(found?.kind == kind)
        #expect(found?.level == level)
    }

    @Test(arguments: [(PrecipitationKind.sleet, 5.0, WeatherAlert.Kind.snow), (.sleet, 0, .rain), (.mixed, 5, .snow),
                      (.mixed, 0, .rain), (.hail, 0, .rain), (.unknown, 0, .rain)])
    func otherKindsOfPrecipitation(kind: PrecipitationKind, depth: Double, expected: WeatherAlert.Kind) {
        #expect(alert { alertHour($0, kind: kind, chance: 1, amount: 1, snowfall: depth) }?.kind == expected)
    }

    @Test func theServicesOwnWordForHeavyCounts() {
        #expect(alert { rainHour($0, amount: 1, condition: .heavyRain) }?.kind == .heavyRain)
        #expect(alert {
            alertHour($0, condition: .heavySnow, kind: .snow, chance: 1, amount: 1, snowfall: 5)
        }?.kind == .heavySnow)
    }

    @Test(arguments: [
        (.thunderstorm, 0.29, 1, nil, 0), (.thunderstorm, 0.3, 0.09, nil, 0),
        (.thunderstorm, 0.3, 0.1, .thunderstorm, 3), (.hail, 0.3, 0.1, .thunderstorm, 3),
        (.severeStorm, 0.3, 0.1, .thunderstorm, 4), (.freezingRain, 0.29, 1, nil, 0),
        (.freezingRain, 0.3, 0.1, .ice, 3),
    ] as [(WeatherCondition, Double, Double, WeatherAlert.Kind?, Int)])
    func stormAndIce(
        condition: WeatherCondition, chance: Double, amount: Double, kind: WeatherAlert.Kind?, level: Int
    ) {
        let found = alert { alertHour($0, condition: condition, kind: .rain, chance: chance, amount: amount) }
        #expect(found?.kind == kind)
        #expect(found?.level ?? 0 == level)
    }

    @Test(arguments: [(20.9, 0), (21, 2), (24.9, 2), (25, 3), (32.9, 3), (33, 4)] as [(Double, Int)])
    func windThresholds(speed: Double, level: Int) {
        for found in [alert { alertHour($0, gust: speed) }, alert { alertHour($0, wind: speed) }] {
            #expect(found?.level ?? 0 == level)
            #expect(found?.kind == (level > 0 ? .stormWind : nil))
            #expect(found?.gust == (level > 0 ? speed : nil))
        }
    }

    @Test(arguments: [(.minor, 1), (.moderate, 2), (.severe, 3), (.extreme, 4), (.unknown, 2)]
        as [(OfficialWarning.Severity, Int)])
    func warningLevels(severity: OfficialWarning.Severity, level: Int) {
        let warning = madeWarning(severity: severity)
        let report = WarningReport(coverage: .available, warnings: [warning, warning])
        let found = WeatherAlert.warnings(in: report, now: start)
        #expect(found.map(\.level) == [level])
        #expect(found.first?.warning == warning)
    }

    // MARK: Spells

    @Test func oneDryHourDoesNotEndASpell() throws {
        let found = WeatherAlert.spells(in: rain(from: start, [2: 1, 3: 3, 5: 1]), now: start)
        try #require(found.count == 1)
        #expect(found[0].start == (try zone.at(6, 10, 11)))
        #expect(found[0].end == (try zone.at(6, 10, 15)))
        #expect(found[0].worstAt == (try zone.at(6, 10, 12)))
        #expect(found[0].amount == 5)
    }

    @Test func twoDryHoursDo() {
        #expect(WeatherAlert.spells(in: rain(from: start, [2: 1, 5: 1]), now: start).count == 2)
    }

    @Test func drizzleJoinsRainButDoesNotStartIt() throws {
        // 0.2 mm is wet, but under the bar.
        let found = WeatherAlert.spells(
            in: rain(from: start, [1: 0.2, 2: 1, 3: 0.2, 4: 0.2, 5: 0.2, 6: 1]), now: start)
        try #require(found.count == 1)
        #expect(found[0].start == (try zone.at(6, 10, 11)))
        #expect(found[0].end == (try zone.at(6, 10, 16)))
        #expect(WeatherAlert.spells(in: rain(from: start, [1: 0.2, 2: 0.2]), now: start).isEmpty)
    }

    @Test func onlyTwelveHoursAhead() {
        #expect(WeatherAlert.spells(in: rain(from: start, [11: 1]), now: start).count == 1)
        #expect(WeatherAlert.spells(in: rain(from: start, [12: 1]), now: start).isEmpty)
        // And nothing that is over.
        let later = start.addingTimeInterval(2 * 3600)
        #expect(WeatherAlert.spells(in: rain(from: start, [1: 1]), now: later).isEmpty)
    }

    @Test func aLongSpellIsReadForTwelveHours() throws {
        let hours = rain(from: start, count: 30, Dictionary(uniqueKeysWithValues: (2..<30).map { ($0, 1.0) }))
        let found = WeatherAlert.spells(in: hours, now: start)
        try #require(found.count == 1)
        #expect(found[0].amount == 12)
        #expect(found[0].end == nil)
    }

    @Test func missingHours() throws {
        // One missing hour is like one dry hour.
        var hours = rain(from: start, [2: 1, 3: 1, 4: 1])
        hours.remove(at: 3)
        #expect(WeatherAlert.spells(in: hours, now: start).count == 1)
        // Two are like two.
        hours = rain(from: start, [2: 1, 3: 1, 4: 1, 5: 1]).filter { ![3, 4].contains(zone.clock($0.date) - 9) }
        let found = WeatherAlert.spells(in: hours, now: start)
        try #require(found.count == 2)
        // What follows is not known, so neither is the end.
        #expect(found[0].end == nil)
        #expect(found[1].end == (try zone.at(6, 10, 15)))
        #expect(WeatherAlert.spells(in: [], now: start).isEmpty)
    }

    @Test func aStormStandsForTheRainThatComesWithIt() throws {
        func kinds(stormAt storm: Int) -> [WeatherAlert.Kind] {
            let hours = madeHours(from: start, count: 24) { index, date in
                (3...6).contains(index)
                    ? rainHour(date, condition: index == storm ? .thunderstorm : .rain) : alertHour(date)
            }
            return WeatherAlert.spells(in: hours, now: start).map(\.kind)
        }
        #expect(kinds(stormAt: 3) == [.thunderstorm])
        #expect(kinds(stormAt: 5) == [.rain, .thunderstorm])
    }

    @Test func acrossMidnight() throws {
        let evening = try zone.at(6, 10, 20)
        let found = try #require(WeatherAlert.spells(
            in: rain(from: evening, [3: 1, 4: 1, 5: 1]), now: evening).first)
        #expect(found.start == (try zone.at(6, 10, 23)))
        #expect(found.end == (try zone.at(6, 11, 2)))
        #expect(found.text(format("en_GB"), timeZone: zone.timeZone) == "Rain from 23:00, about 3 mm.")
    }

    /// The clock goes from 01:59 to 03:00 on 29 March and from 02:59 back to 02:00 on 25 October.
    @Test(arguments: [(3, 29, 5), (10, 25, 3)])
    func acrossClockChanges(month: Int, day: Int, endsAt: Int) throws {
        let evening = try zone.at(month, day - 1, 22)
        let found = WeatherAlert.spells(in: rain(from: evening, [3: 1, 4: 1, 5: 1]), now: evening)
        try #require(found.count == 1)
        #expect(found[0].start == (try zone.at(month, day, 1)))
        #expect(found[0].end == (try zone.at(month, day, endsAt)))
        #expect(found[0].text(format("en_GB"), timeZone: zone.timeZone) == "Rain from 01:00, about 3 mm.")
    }
}
