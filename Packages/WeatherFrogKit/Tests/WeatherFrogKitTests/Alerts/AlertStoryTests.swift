import Foundation
import Testing
@testable import WeatherFrogKit

/// What a person reads over a day of looks, sentence by sentence.
@Suite struct AlertStoryTests {
    private let zone: TestZone
    /// 09:00.
    private let start: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
    }

    private func at(_ hour: Int, _ minute: Int = 0) throws -> Date { try zone.at(6, 10, hour, minute) }

    private func text(_ alert: WeatherAlert) -> String { alert.text(format("en_CZ"), timeZone: zone.timeZone) }

    /// The hours of a day by the clock from 09:00 on. The rest is dry and calm.
    private func hours(_ change: [Int: (Date) -> HourForecast], from first: Int = 9) throws -> [HourForecast] {
        madeHours(from: try at(first), count: 40) { index, date in change[first + index]?(date) ?? alertHour(date) }
    }

    private func rainy(_ amounts: [Int: Double], from first: Int = 9) throws -> [HourForecast] {
        try hours(amounts.mapValues { amount in { rainHour($0, amount: amount) } }, from: first)
    }

    private func says(_ phone: inout Phone, _ hours: [HourForecast], at now: Date) throws -> [String] {
        try phone.look(try alertForecast(hours, at: now), at: now).schedule.map { text($0.alert) }
    }

    /// What the hours give when they are first seen at 09:00.
    private func says(_ hours: [HourForecast]) throws -> [String] {
        var phone = Phone()
        return try says(&phone, hours, at: start)
    }

    private func storm(_ date: Date) -> HourForecast { rainHour(date, condition: .thunderstorm) }

    private func gust(_ speed: Double) -> (Date) -> HourForecast { { alertHour($0, gust: speed) } }

    private func snow(_ date: Date) -> HourForecast {
        alertHour(date, condition: .snow, kind: .snow, chance: 0.8, amount: 1, snowfall: 10)
    }

    // MARK: Every time belongs to what is said of it

    @Test func theFirstNoticeSaysWhenItGetsWorse() throws {
        #expect(try says(rainy([15: 0.5, 16: 0.5, 17: 0.5, 18: 0.5, 19: 0.5, 20: 9]))
            == ["Rain from 15:00, heavy from 20:00, about 12 mm."])
        #expect(try says(hours([15: storm, 16: storm, 18: { rainHour($0, condition: .severeStorm) }]))
            == ["Thunderstorm at 15:00, severe from 18:00."])
        #expect(try says(hours([15: { rainHour($0, amount: 2) }, 16: { rainHour($0, amount: 2) }, 17: snow]))
            == ["Rain from 15:00, snow from 17:00, about 5 mm of water."])
    }

    @Test func snowIsNotCreditedWithRain() throws {
        #expect(try says(hours([15: snow, 16: { rainHour($0, amount: 2) }]))
            == ["Snow from 15:00, about 1 mm of water."])
    }

    @Test func theSecondNoticeCountsFromItsOwnTime() throws {
        var phone = Phone()
        _ = try says(&phone, rainy([15: 2]), at: start)
        #expect(try says(&phone, rainy([15: 2, 16: 7, 17: 7, 18: 7.5]), at: try at(14, 10))
            == ["Heavy rain from 18:00, about 8 mm."])
        var other = Phone()
        _ = try says(&other, rainy([15: 1]), at: start)
        #expect(try says(&other, rainy([15: 1, 16: 1, 17: 3, 18: 3]), at: try at(14, 10))
            == ["Heavier rain from 17:00, about 6 mm."])
    }

    /// The first of two equally bad hours is meant.
    @Test func worseFromTheFirstBadHour() throws {
        #expect(try says(rainy([15: 1, 16: 9, 17: 1, 18: 9])) == ["Rain from 15:00, heavy from 16:00, about 20 mm."])
    }

    @Test func drizzleCountsInTheSum() throws {
        #expect(try says(rainy([15: 1, 16: 0.4, 17: 0.4, 18: 0.4, 19: 1])) == ["Rain from 15:00, about 3 mm."])
    }

    // MARK: What is there already

    @Test func worseToComeIsNewsWhileItRuns() throws {
        let windy = try hours([9: gust(22), 10: gust(22), 11: gust(23), 12: gust(35)])
        var phone = Phone()
        let plan = try phone.look(try alertForecast(windy, at: try at(9, 20)), at: try at(9, 20))
        #expect(plan.schedule.map { text($0.alert) } == ["Gusts up to 35 m/s from 12:00."])
        #expect(plan.schedule.map(\.fireAt) == [try at(11)])
        for now in [try at(10, 20), try at(11, 20), try at(12, 20)] {
            #expect(try says(&phone, windy, at: now).isEmpty)
        }
    }

    @Test func rainThatGoesOnAndGetsWorseIsNoNewSpell() throws {
        for now in [try at(16, 55), try at(17, 5)] {
            var phone = Phone()
            _ = try says(&phone, rainy([15: 1, 16: 1]), at: start)
            var amounts = Dictionary(uniqueKeysWithValues: (16...20).map { ($0, 1.0) })
            amounts[21] = 12
            amounts[22] = 12
            // With the past hours, and as a service that sends none.
            #expect(try says(&phone, rainy(amounts), at: now) == ["Heavy rain from 21:00, about 24 mm."])
            var other = Phone()
            _ = try says(&other, rainy([15: 1, 16: 1]), at: start)
            let rest = try rainy(amounts, from: zone.clock(now))
            #expect(try says(&other, rest, at: now) == ["Heavy rain from 21:00, about 24 mm."])
        }
    }

    @Test func aDayOfRainIsStillReadAfterTwelveHours() throws {
        var amounts = Dictionary(uniqueKeysWithValues: (10...30).map { ($0, 1.0) })
        var phone = Phone()
        #expect(try says(&phone, rainy(amounts), at: start) == ["Rain from 10:00, about 12 mm."])
        for hour in 10...24 { #expect(try says(&phone, rainy(amounts), at: try at(hour, 30)).isEmpty) }
        amounts[29] = 9
        #expect(try says(&phone, rainy(amounts), at: try at(25)) == ["Heavy rain from 05:00, about 10 mm."])
    }

    // MARK: Which spell is which

    /// Announced for 12:00 to 16:00, but over at 15:00. The next rain is another one.
    @Test(arguments: [9, 15]) func aLaterSpellIsNotSwallowed(first: Int) throws {
        for end in [15, 20] {
            var phone = Phone()
            _ = try says(&phone, rainy(Dictionary(uniqueKeysWithValues: (12...end).map { ($0, 1.0) })), at: start)
            let changed = try rainy([12: 1, 13: 1, 14: 1, 18: 2, 19: 2, 20: 2], from: first)
            #expect(try says(&phone, changed, at: try at(15, 30)) == ["Rain from 18:00, about 6 mm."])
            #expect(try says(&phone, changed, at: try at(16, 30)).isEmpty)
        }
    }

    @Test func theClosestSpellKeepsItsNotice() throws {
        var phone = Phone()
        // At 11:30 the rain at 12:00 is told and that at 15:00 waits. One at 14:00 may be either, and is nearer
        // to the second.
        _ = try says(&phone, rainy([12: 1, 15: 1]), at: start)
        let moved = try phone.look(try alertForecast(try rainy([14: 1]), at: try at(11, 30)), at: try at(11, 30))
        #expect(moved.schedule.map(\.fireAt) == [try at(13)])
        #expect(moved.withdraw.isEmpty)
    }

    @Test func aLongSpellThatStartsLaterStaysSilent() throws {
        var phone = Phone()
        _ = try says(&phone, rainy(Dictionary(uniqueKeysWithValues: (12...20).map { ($0, 1.0) })), at: start)
        let later = try rainy(Dictionary(uniqueKeysWithValues: (15...20).map { ($0, 1.0) }))
        #expect(try says(&phone, later, at: try at(11, 30)).isEmpty)
    }

    @Test func noTwoSpellsShareAName() throws {
        var phone = Phone()
        // At the same hour in two towns, both of them the current location.
        let first = try phone.look(try alertForecast(try rainy([12: 1]), at: start), at: start)
        let oslo = try alertForecast(try rainy([12: 1]), place: try Places.oslo(), at: start)
        let second = try phone.look(oslo, at: start)
        #expect(second.withdraw == first.schedule.map(\.id))
        #expect(second.schedule.count == 1)
        #expect(second.schedule.map(\.id) != first.schedule.map(\.id))
    }

    /// Made-up days, looked at again and again: every spell rings, and again only for a higher level.
    @Test(arguments: [true, false]) func anUnchangedForecastRingsOncePerSpellAndLevel(hasPastHours: Bool) throws {
        var random = Seeded(state: 17)
        for _ in 0..<100 {
            let amounts = (0..<48).map { _ in
                Double.random(in: 0...1, using: &random) < 0.6 ? 0 : [0.2, 1, 3, 9].randomElement(using: &random)!
            }
            let isStorm = (0..<48).map { _ in Double.random(in: 0...1, using: &random) < 0.12 }
            let made = madeHours(from: start, count: 48) { index, date in
                if isStorm[index] { return storm(date) }
                return amounts[index] > 0 ? rainHour(date, amount: amounts[index]) : alertHour(date)
            }
            var phone = Phone()
            var waiting: [String: AlertNotice] = [:]
            var rung: [AlertNotice] = []
            var now = start.addingTimeInterval(60)
            func pass(to time: Date) {
                rung += waiting.values.filter { $0.fireAt <= time }
                waiting = waiting.filter { $0.value.fireAt > time }
            }
            while now < start.addingTimeInterval(47 * 3600) {
                pass(to: now)
                let sent = hasPastHours ? made : made.filter { $0.date.addingTimeInterval(3600) > now }
                let plan = try phone.look(try alertForecast(sent, at: now), at: now)
                #expect(Set(plan.finished).isDisjoint(with: plan.schedule.map(\.id)))
                for id in plan.withdraw { waiting[id] = nil }
                for notice in plan.schedule { waiting[notice.id] = notice }
                #expect(Set(waiting.keys) == Set(phone.record.pending.map(\.id)))
                pass(to: now)
                now += Double(Int.random(in: 20...60, using: &random)) * 60
            }
            for (id, notices) in Dictionary(grouping: rung, by: \.id) {
                let levels = notices.map(\.alert.level)
                #expect(zip(levels, levels.dropFirst()).allSatisfy { $0 < $1 }, "\(id) \(levels)")
            }
            let spells = WeatherAlert.spells(in: made, now: start, horizon: .infinity)
                .filter { $0.start > start && $0.start < start.addingTimeInterval(40 * 3600) }
            for spell in spells {
                #expect(rung.contains { $0.alert.family == spell.family && $0.alert.start == spell.start })
            }
        }
    }

    /// Every look brings other weather. What the record believes to wait is what the system has.
    @Test func recordAndSystemAgreeWhateverChanges() throws {
        var random = Seeded(state: 3)
        for _ in 0..<100 {
            var phone = Phone()
            var waiting = Set<String>()
            for minutes in stride(from: 0, to: 30 * 60, by: 40) {
                let now = start.addingTimeInterval(Double(minutes) * 60)
                let made = madeHours(from: start, count: 48) { _, date in
                    switch Int.random(in: 0..<8, using: &random) {
                    case 0: storm(date)
                    case 1, 2: rainHour(date, amount: 1)
                    case 3: rainHour(date, amount: 9)
                    case 4: alertHour(date, gust: 26)
                    default: alertHour(date)
                    }
                }
                waiting.subtract(phone.record.pending.filter { $0.fireAt <= now }.map(\.id))
                let plan = try phone.look(try alertForecast(made, at: now), at: now)
                let scheduled = plan.schedule.map(\.id)
                #expect(waiting.isSuperset(of: plan.withdraw))
                #expect(Set(scheduled).count == scheduled.count)
                #expect(Set(plan.finished + plan.withdraw).isDisjoint(with: scheduled))
                waiting.subtract(plan.withdraw)
                waiting.formUnion(scheduled)
                #expect(waiting == Set(phone.record.pending.map(\.id)))
            }
        }
    }

    // MARK: Thunderstorms and the rain with them

    @Test func aMissingHourAfterAStormHidesNoLaterRain() throws {
        var made = try hours([10: storm, 18: { rainHour($0, amount: 5) }, 19: { rainHour($0, amount: 5) }])
        let all = ["Thunderstorm at 10:00.", "Rain from 18:00, about 10 mm."]
        #expect(try says(made) == all)
        made.remove(at: 2)
        #expect(try says(made) == all)
    }

    /// Thunder at 14:00, dry at 15:00, rain from 16:00 on. The service sends no past hours.
    @Test(arguments: [[12, 13, 14, 15], [12, 15]])
    func theRainOfAStormStaysSilentOnceTheStormIsOver(looks: [Int]) throws {
        var phone = Phone()
        var said: [String] = []
        for hour in looks {
            let made = try hours([14: storm, 16: { rainHour($0) }, 17: { rainHour($0) }], from: hour)
            said += try says(&phone, made, at: try at(hour, 10))
        }
        #expect(said == ["Thunderstorm at 14:00."])
    }

    @Test func aStormThatMovesLaterLeavesItsRainSilent() throws {
        func made(_ thunder: Int) throws -> [HourForecast] {
            let rain: (Date) -> HourForecast = { rainHour($0) }
            return try hours(Dictionary(uniqueKeysWithValues: (15...18).map { ($0, $0 == thunder ? storm : rain) }))
        }
        var phone = Phone()
        #expect(try says(&phone, made(15), at: try at(14, 5)) == ["Thunderstorm at 15:00."])
        #expect(try says(&phone, made(17), at: try at(14, 25)).isEmpty)
    }

    /// The storm had too little rain to count as rain of its own.
    @Test func whatIsLeftOfAnAnnouncedDryStormIsNoNews() throws {
        var phone = Phone()
        let dry = try hours([15: { rainHour($0, amount: 0.2, condition: .thunderstorm) }])
        #expect(try says(&phone, dry, at: try at(14, 5)) == ["Thunderstorm at 15:00."])
        #expect(try says(&phone, rainy([15: 1]), at: try at(14, 25)).isEmpty)
    }

    @Test func rainWhoseStormIsCalledOffIsNews() throws {
        var phone = Phone()
        _ = try says(&phone, hours([15: storm, 16: { rainHour($0) }]), at: start)
        #expect(try says(&phone, rainy([15: 1, 16: 1]), at: try at(10)) == ["Rain from 15:00, about 2 mm."])
    }

    // MARK: Official warnings

    @Test func theNextWarningOfTheSameNameRings() throws {
        func look(_ phone: inout Phone, _ link: String?, _ now: Date) throws -> Int {
            let warnings = link.map { [madeWarning("Tornado Warning", severity: .extreme, link: $0)] } ?? []
            let plan = try phone.look(try alertForecast(nil, warnings: warnings, at: now), at: now)
            #expect(Set(plan.finished).isDisjoint(with: plan.schedule.map(\.id)))
            return plan.schedule.count
        }
        var phone = Phone()
        #expect(try look(&phone, "1", start) == 1)
        #expect(try look(&phone, nil, try at(10)) == 0)
        #expect(try look(&phone, "2", try at(11)) == 1)
        #expect(try look(&phone, "2", try at(12)) == 0)
        // Nobody looked in between, so nobody saw that the first one was gone.
        #expect(try look(&phone, "3", try at(18)) == 1)
        // Gone for some hours and back under its own link.
        #expect(try look(&phone, nil, try at(19)) == 0)
        #expect(try look(&phone, nil, try at(22)) == 0)
        #expect(try look(&phone, "3", try at(23)) == 0)
        // A day without a look: the same one is still known.
        #expect(try look(&phone, "3", try at(23 + 25)) == 0)
    }

    @Test func warningsForTwoRegionsCanBeToldApart() throws {
        var phone = Phone()
        let warnings = ["North", "South"].map { madeWarning("Storm", region: $0) }
        let plan = try phone.look(try alertForecast(nil, warnings: warnings, at: start), at: start)
        #expect(plan.schedule.map { text($0.alert) } == ["Storm\nNorth\nSample Agency", "Storm\nSouth\nSample Agency"])
    }

    // MARK: Travelling

    /// The current location has the same `id` everywhere.
    @Test func anotherTownHasItsOwnAlerts() throws {
        var phone = Phone()
        func look(_ amounts: [Int: Double], _ place: Coordinate, _ now: Date) throws -> [String] {
            try phone.look(try alertForecast(try rainy(amounts), place: place, at: now), at: now)
                .schedule.map { text($0.alert) }
        }
        let prague = try Places.prague()
        let ostrava = try #require(Coordinate(latitude: 49.83, longitude: 18.28))
        let suburb = try #require(Coordinate(latitude: 50.03, longitude: 14.6))
        #expect(try look([16: 1, 17: 1], prague, try at(15, 5)).count == 1)
        #expect(try look([16: 1, 17: 1], suburb, try at(15, 10)).isEmpty)
        #expect(try look([17: 1, 18: 1], ostrava, try at(15, 15)) == ["Rain from 17:00, about 2 mm."])
        #expect(try look([16: 1, 17: 1], prague, try at(15, 20)).isEmpty)
    }

    // MARK: Old forecasts

    @Test func anOlderForecastChangesNothing() throws {
        var phone = Phone()
        let old = try alertForecast(try rainy([:]), at: start)
        _ = try says(&phone, rainy([16: 1]), at: try at(10))
        let late = try phone.look(old, at: try at(10, 10))
        #expect(late.withdraw.isEmpty)
        #expect(phone.record.pending.count == 1)
    }
}

/// The same made-up days in every run.
private struct Seeded: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
