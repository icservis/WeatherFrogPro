import Foundation
import Testing
@testable import WeatherFrogKit

/// SplitMix64, so that a failure can be repeated from its seed.
private struct Seeded: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}

@Suite struct OutlookRandomTests {
    @Test(arguments: ["Europe/Prague", "Australia/Sydney", "Asia/Kolkata", "Africa/Cairo"])
    func whatMustAlwaysHold(identifier: String) throws {
        let zone = try TestZone(identifier)
        // Around both clock changes of Europe, a plain week, and the day that has no midnight in Cairo.
        let starts = [try zone.at(3, 27), try zone.at(10, 23), try zone.at(6, 8), try zone.at(4, 23)]
        var seen = Set<String>()
        for seed in 0..<600 {
            var random = Seeded(state: UInt64(seed))
            let start = starts[seed % 4].addingTimeInterval(Double(Int.random(in: 0..<72, using: &random)) * 3600)
            let now = start.addingTimeInterval(Double.random(in: -1800..<7200, using: &random))
            var wet = Bool.random(using: &random)
            let turns = [0.005, 0.03, 0.15, 0.5][Int.random(in: 0..<4, using: &random)]
            let holes = Bool.random(using: &random) ? 0.02 : 0
            var hours: [HourForecast] = []
            for index in 0..<Int.random(in: 0..<260, using: &random) {
                if Double.random(in: 0..<1, using: &random) < turns { wet.toggle() }
                if Double.random(in: 0..<1, using: &random) < holes { continue }
                hours.append(madeHour(
                    start.addingTimeInterval(Double(index) * 3600),
                    temperature: Double.random(in: -20...35, using: &random),
                    chance: wet ? 0.6 : 0.1, amount: wet ? 0.5 : 0))
            }
            hours.shuffle(using: &random)
            if let double = hours.first { hours.append(double) }
            let headline: Headline? = Bool.random(using: &random)
                ? try observed(Bool.random(using: &random) ? .rain : .clear, at: now) : nil

            guard let outlook = Outlook(
                hours: hours, days: [], headline: headline, now: now, timeZone: zone.timeZone)
            else { continue }
            for locale in ["en_GB", "cs_CZ", "en_US", "cs_CZ@hours=h12"] {
                let text = outlook.text(format(locale))
                #expect(text.hasSuffix(".") && text.count > 1 && !text.contains(".."), "seed \(seed): \(text)")
                #expect(!text.contains("%") && !text.contains("outlook."), "seed \(seed): \(text)")
            }
            if let precipitation = outlook.precipitation {
                seen.insert(String(String(describing: precipitation).prefix { $0 != "(" }))
                check(precipitation, hours: hours, now: now, zone: zone, seed: seed)
            }
            if case .warmest(let date) = outlook.temperature { #expect(date > now, "seed \(seed)") }
        }
        // The random forecasts reach the cases worth checking.
        #expect(seen.isSuperset(of: ["stops", "dryUntil", "dryUntilDay", "dryForDays", "staysWet"]), "\(seen)")
    }

    private func check(
        _ precipitation: Outlook.Precipitation, hours: [HourForecast], now: Date, zone: TestZone, seed: Int
    ) {
        let upcoming = LocalHours.upcoming(hours, at: now)
        /// Every hour from now to `end` is there and dry.
        func isKnownDry(until end: Date) -> Bool {
            var covered = now
            for hour in upcoming where hour.date < end {
                if hour.date > covered || hour.precipitationAmount > 0 { return false }
                covered = LocalHours.end(of: hour)
            }
            return covered >= end
        }
        func isDry(_ date: Date) -> Bool { upcoming.first { $0.date == date }?.precipitationAmount == 0 }
        /// Dry, and the hour after it too: one dry hour does not end a spell.
        func isStop(_ date: Date) -> Bool { isDry(date) && isDry(date.addingTimeInterval(LocalHours.length)) }
        let calendar = LocalHours.calendar(zone.timeZone)
        let today = LocalHours.day(of: now, in: calendar)
        /// A time alone means the next one the clock shows.
        func isClearAlone(_ date: Date) -> Bool {
            date < today.end || zone.clock(now) >= 6 && zone.clock(date) < 6
                && date < LocalHours.day(of: today.end, in: calendar).end
        }
        func isWet(_ date: Date) -> Bool { (upcoming.first { $0.date == date }?.precipitationAmount ?? 0) > 0 }

        switch precipitation {
        case .dryUntil(let date), .stops(let date), .showersPossible(until: let date), .snowPossible(until: let date):
            #expect(isClearAlone(date), "seed \(seed)")
        case .stopsAndReturns(let date, let from, let until):
            #expect(date < today.end && from < today.end && isClearAlone(until), "seed \(seed)")
        case .stopsThenReturns(let date, let again):
            #expect(date < today.end && again < today.end, "seed \(seed)")
        default:
            break
        }
        switch precipitation {
        case .dryUntil(let date), .dryUntilTomorrow(let date), .dryUntilDay(let date):
            #expect(date > now && isKnownDry(until: date) && isWet(date), "seed \(seed)")
        case .dryForDays(let count):
            var day = LocalHours.day(of: now, in: calendar)
            for _ in 0..<count { day = LocalHours.day(of: day.end, in: calendar) }
            #expect((1...7).contains(count) && isKnownDry(until: day.end), "seed \(seed)")
        case .stops(let date), .stopsTomorrow(let date), .stopsOn(let date), .showersPossible(until: let date),
             .snowPossible(until: let date):
            #expect(date > now && isStop(date), "seed \(seed)")
        case .stopsAndReturns(let date, let from, let until):
            #expect(date > now && from > date && until > from, "seed \(seed)")
            #expect(isStop(date) && isWet(from) && isStop(until), "seed \(seed)")
        case .stopsThenReturns(let date, let again):
            #expect(date > now && again > date && isStop(date) && isWet(again), "seed \(seed)")
        case .staysWet:
            #expect(isWet(upcoming[0].date), "seed \(seed)")
            let day = upcoming[0].date.addingTimeInterval(23 * LocalHours.length)
            #expect(upcoming.contains { $0.date == day }, "seed \(seed)")
        }
    }
}
