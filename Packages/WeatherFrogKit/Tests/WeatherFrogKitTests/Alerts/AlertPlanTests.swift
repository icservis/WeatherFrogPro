import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct AlertPlanTests {
    private let zone: TestZone
    /// 09:00.
    private let start: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
    }

    private func at(_ hour: Int, _ minute: Int = 0) throws -> Date { try zone.at(6, 10, hour, minute) }

    /// Rain in the given hours of the day, in mm, as forecast at `now`.
    private func rainy(_ amounts: [Int: Double], at now: Date, lifetime: TimeInterval = 24 * 3600) throws -> Forecast {
        let byIndex = Dictionary(uniqueKeysWithValues: amounts.map { ($0.key - 9, $0.value) })
        return try alertForecast(rain(from: start, count: 30, byIndex), at: now, lifetime: lifetime)
    }

    @Test func anHourBeforeOrAtOnce() throws {
        var phone = Phone()
        let plan = try phone.look(try rainy([15: 1], at: start), at: start)
        #expect(plan.schedule.map(\.fireAt) == [try at(14)])
        #expect(plan.withdraw.isEmpty && plan.withheld.isEmpty && plan.finished.isEmpty)

        var late = Phone()
        let now = try at(14, 20)
        #expect(try late.look(try rainy([15: 1], at: now), at: now).schedule.map(\.fireAt) == [now])
    }

    @Test func theSameForecastStaysSilent() throws {
        var phone = Phone()
        #expect(try phone.look(try rainy([15: 1, 16: 1], at: start), at: start).schedule.count == 1)
        for now in [start, try at(10), try at(14), try at(14, 30), try at(15, 30), try at(16, 59)] {
            let plan = try phone.look(try rainy([15: 1, 16: 1], at: now), at: now)
            #expect(plan.schedule.isEmpty && plan.withdraw.isEmpty && plan.finished.isEmpty)
        }
        let over = try phone.look(try rainy([15: 1, 16: 1], at: try at(17)), at: try at(17))
        #expect(over.finished.count == 1)
        #expect(over.record.entries.isEmpty)
    }

    @Test func aWaitingNoticeIsReplacedAndTakenBack() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([15: 1], at: start), at: start)
        let moved = try phone.look(try rainy([16: 2], at: try at(10)), at: try at(10))
        #expect(moved.schedule.map(\.id) == first.schedule.map(\.id))
        #expect(moved.schedule.map(\.fireAt) == [try at(15)])
        #expect(moved.withdraw.isEmpty)
        let gone = try phone.look(try rainy([:], at: try at(11)), at: try at(11))
        #expect(gone.withdraw == first.schedule.map(\.id))
        #expect(gone.record.entries.isEmpty)
        // It was never shown, so it is news when it returns.
        #expect(try phone.look(try rainy([16: 2], at: try at(12)), at: try at(12)).schedule.count == 1)
    }

    @Test func anAnnouncedSpellThatVanishesAndReturnsIsSilent() throws {
        var phone = Phone()
        _ = try phone.look(try rainy([15: 1], at: start), at: start)
        let now = try at(14, 10)
        #expect(try phone.look(try rainy([:], at: now), at: now).withdraw.isEmpty)
        let back = try phone.look(try rainy([15: 1], at: try at(14, 20)), at: try at(14, 20))
        #expect(back.schedule.isEmpty)
    }

    @Test func worseIsAnnouncedAgainWithItsWorstHour() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([15: 1, 16: 1, 17: 1], at: start), at: start)
        let now = try at(14, 10)
        let worse = try phone.look(try rainy([15: 1, 16: 1, 17: 9], at: now), at: now)
        #expect(worse.schedule.map(\.id) == first.schedule.map(\.id))
        #expect(worse.schedule.map(\.alert.kind) == [.heavyRain])
        #expect(worse.schedule.map(\.alert.start) == [try at(17)])
        #expect(worse.schedule.map(\.fireAt) == [try at(16)])
        // Known now, whether it gets better or stays.
        let later = try at(16, 5)
        #expect(try phone.look(try rainy([16: 1, 17: 9], at: later), at: later).schedule.isEmpty)
        #expect(try phone.look(try rainy([16: 1, 17: 1], at: later), at: later).schedule.isEmpty)
        #expect(try phone.look(try rainy([16: 1, 17: 9], at: later), at: later).schedule.isEmpty)
    }

    @Test func moreOfTheSameLevelIsNoNews() throws {
        var phone = Phone()
        _ = try phone.look(try rainy([15: 1], at: start), at: start)
        let now = try at(14, 10)
        #expect(try phone.look(try rainy([15: 2, 16: 2], at: now), at: now).schedule.isEmpty)
    }

    @Test func aWorseningThatPassesWhileItWaitsIsTakenBack() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([15: 1, 16: 1, 17: 1], at: start), at: start)
        _ = try phone.look(try rainy([15: 1, 16: 1, 17: 9], at: try at(14, 10)), at: try at(14, 10))
        let better = try phone.look(try rainy([15: 1, 16: 1, 17: 1], at: try at(15)), at: try at(15))
        #expect(better.schedule.isEmpty)
        #expect(better.withdraw == first.schedule.map(\.id))
    }

    /// The rule "again when it starts more than two hours earlier" needs no code of its own: told means at most
    /// an hour before the start, so only a waiting notice can move that far.
    @Test func muchEarlierRingsEarlier() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([20: 1], at: start), at: start)
        let earlier = try phone.look(try rainy([15: 1], at: try at(10)), at: try at(10))
        #expect(earlier.withdraw == first.schedule.map(\.id))
        #expect(earlier.schedule.map(\.fireAt) == [try at(14)])
    }

    @Test func aSecondSpellHasItsOwnAlert() throws {
        var phone = Phone()
        let plan = try phone.look(try rainy([12: 1, 16: 1], at: start), at: start)
        #expect(plan.schedule.map(\.fireAt) == [try at(11), try at(15)])
        #expect(Set(plan.schedule.map(\.id)).count == 2)
        // The first is announced, the second still waits.
        let now = try at(11, 30)
        let second = try phone.look(try rainy([12: 1, 17: 1], at: now), at: now)
        #expect(second.schedule.map(\.id) == [plan.schedule[1].id])
        #expect(second.schedule.map(\.fireAt) == [try at(16)])
    }

    @Test func whatIsRunningWhenFirstSeenIsNotAnnounced() throws {
        var phone = Phone()
        let now = try at(9, 20)
        let plan = try phone.look(try rainy([9: 1, 10: 1, 11: 1, 12: 1], at: now), at: now)
        #expect(plan.schedule.isEmpty)
        // Until it gets worse.
        let worse = try phone.look(try rainy([9: 1, 10: 1, 11: 1, 12: 9], at: now), at: now)
        #expect(worse.schedule.map(\.alert.start) == [try at(12)])
        // The worst is here already: out of the window.
        var other = Phone()
        _ = try other.look(try rainy([9: 1, 10: 1], at: now), at: now)
        #expect(try other.look(try rainy([9: 9, 10: 1], at: now), at: now).schedule.isEmpty)
    }

    @Test func aRunningSpellWhoseFirstHoursAreGoneIsTheSame() throws {
        var phone = Phone()
        _ = try phone.look(try rainy([11: 1, 12: 1, 13: 1, 14: 1], at: start), at: start)
        // The service sends no past hours.
        let now = try at(13, 10)
        let hours = rain(from: try at(13), [0: 1, 1: 1])
        #expect(try phone.look(try alertForecast(hours, at: now), at: now).schedule.isEmpty)
    }

    @Test func rainThatIsLeftOfAnAnnouncedStormIsNoNews() throws {
        var phone = Phone()
        let storm = madeHours(from: start, count: 24) { index, date in
            index == 3 ? rainHour(date, condition: .thunderstorm) : alertHour(date)
        }
        #expect(try phone.look(try alertForecast(storm, at: start), at: start).schedule.map(\.alert.kind)
            == [.thunderstorm])
        let now = try at(11, 10)
        #expect(try phone.look(try rainy([12: 1], at: now), at: now).schedule.isEmpty)
    }

    // MARK: Expiry

    @Test func noNoticeOutlivesItsForecast() throws {
        var phone = Phone()
        // Expires at 14:00, which is when the notice would appear.
        let forecast = try rainy([15: 1], at: start, lifetime: 5 * 3600)
        let plan = try phone.look(forecast, at: start)
        #expect(plan.schedule.isEmpty)
        #expect(plan.withheld.map(\.outlivesForecast) == [true])
        #expect(plan.record.entries.isEmpty)
        // A later forecast lasts long enough.
        let now = try at(13, 30)
        #expect(try phone.look(try rainy([15: 1], at: now, lifetime: 3600), at: now).schedule.count == 1)
    }

    @Test func aWaitingNoticeIsTakenBackWhenItsNewTimeIsPastTheExpiry() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([11: 1], at: start, lifetime: 2 * 3600), at: start)
        let now = try at(9, 30)
        let plan = try phone.look(try rainy([13: 1], at: now, lifetime: 3600), at: now)
        #expect(plan.withdraw == first.schedule.map(\.id))
        #expect(plan.withheld.count == 1)
    }

    @Test func theSwitchLetsThemThrough() throws {
        #expect(AlertPlan.mayOutliveForecast == false)
        var phone = Phone()
        let plan = try phone.look(try rainy([15: 1], at: start, lifetime: 3600), at: start, mayOutlive: true)
        #expect(plan.schedule.map(\.outlivesForecast) == [true])
        #expect(plan.withheld.isEmpty)
    }

    @Test func anExpiredOrMissingForecastChangesNothing() throws {
        var phone = Phone()
        _ = try phone.look(try rainy([15: 1], at: start), at: start)
        let before = phone.record.entries
        let now = try at(12)
        for forecast in [try rainy([:], at: start, lifetime: 3600), try alertForecast(nil, at: now)] {
            let plan = try phone.look(forecast, at: now)
            #expect(plan.schedule.isEmpty && plan.withdraw.isEmpty && plan.finished.isEmpty)
            #expect(phone.record.entries == before)
        }
    }

    // MARK: Places

    @Test func anotherPlaceTakesBackWhatWaits() throws {
        var phone = Phone()
        let first = try phone.look(try rainy([15: 1], at: start), at: start)
        phone.place = "town-1"
        let other = try phone.look(try rainy([15: 1], at: start), at: start)
        #expect(other.withdraw == first.schedule.map(\.id))
        #expect(other.schedule.count == 1)
        #expect(other.schedule.map(\.id) != first.schedule.map(\.id))
    }

    @Test func whatWasAnnouncedForAPlaceIsRememberedOnReturn() throws {
        var phone = Phone()
        let now = try at(14, 10)
        _ = try phone.look(try rainy([15: 1], at: now), at: now)
        phone.place = "town-1"
        _ = try phone.look(try rainy([:], at: now), at: now)
        phone.place = "here"
        #expect(try phone.look(try rainy([15: 1], at: now), at: now).schedule.isEmpty)
    }

    // MARK: Official warnings

    @Test func aWarningIsAnnouncedOnceAndAgainWhenWorse() throws {
        var phone = Phone()
        func look(_ warnings: [OfficialWarning], _ now: Date) throws -> [AlertNotice] {
            try phone.look(try alertForecast(nil, warnings: warnings, at: now), at: now).schedule
        }
        let first = try look([madeWarning()], start)
        #expect(first.map(\.fireAt) == [start])
        #expect(first.map(\.alert.warning) == [madeWarning()])
        // Renewed under a new link, and after a gap under the old one.
        #expect(try look([madeWarning(link: "b")], try at(10)).isEmpty)
        #expect(try look([], try at(11)).isEmpty)
        #expect(try look([madeWarning(link: "b")], try at(12)).isEmpty)
        #expect(try look([madeWarning(severity: .severe, link: "b")], try at(13)).map(\.id) == first.map(\.id))
        #expect(try look([madeWarning(severity: .moderate, link: "b")], try at(14)).isEmpty)
        #expect(try look([madeWarning(link: "b"), madeWarning("Bouřky")], try at(15)).count == 1)
        // Forgotten a day after it was last seen.
        #expect(try look([], start.addingTimeInterval(40 * 3600)).isEmpty)
        #expect(phone.record.entries.isEmpty)
    }

    @Test(arguments: [WarningReport.Coverage.temporarilyUnavailable, .unsupported, .unknown])
    func noCoverageIsNoNews(coverage: WarningReport.Coverage) throws {
        var phone = Phone()
        let forecast = try alertForecast(nil, warnings: [madeWarning()], coverage: coverage, at: start)
        #expect(try phone.look(forecast, at: start).schedule.isEmpty)
    }
}
