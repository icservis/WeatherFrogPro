import Foundation
import Testing
@testable import WeatherFrogKit

/// 10 June 2026 is a Wednesday. Unless said otherwise it is 09:30 in Prague.
@Suite struct OutlookTests {
    private let zone: TestZone
    private let start: Date
    private let now: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
        now = try zone.at(6, 10, 9, 30)
    }

    private func outlook(
        _ hours: [HourForecast], days: [DayForecast] = [], headline: Headline? = nil, now: Date? = nil,
        in other: TestZone? = nil
    ) -> Outlook? {
        Outlook(
            hours: hours, days: days, headline: headline, now: now ?? self.now,
            timeZone: (other ?? zone).timeZone)
    }

    private func precipitation(
        _ hours: [HourForecast], headline: Headline? = nil, now: Date? = nil, in other: TestZone? = nil
    ) -> Outlook.Precipitation? {
        outlook(hours, headline: headline, now: now, in: other)?.precipitation
    }

    // MARK: Wet and dry

    @Test(arguments: [(0.3, 0.1, true), (0.29, 0.1, false), (0.3, 0.09, false), (1.0, 0.0, false), (0.0, 5.0, false)])
    func wetFromBothThresholds(chance: Double, amount: Double, wet: Bool) throws {
        let hours = madeHours(from: start, count: 6) {
            madeHour($1, chance: $0 == 2 ? chance : 0, amount: $0 == 2 ? amount : 0)
        }
        let expected: Outlook.Precipitation? = wet ? .dryUntil(try zone.at(6, 10, 11)) : nil
        #expect(precipitation(hours) == expected)
    }

    @Test func stopsAtTheFirstDryHour() throws {
        #expect(precipitation(rainyHours(from: start, count: 24, wet: [0])) == .stops(try zone.at(6, 10, 10)))
    }

    @Test func oneDryHourDoesNotEndASpellButTwoDo() throws {
        #expect(precipitation(rainyHours(from: start, count: 24, wet: [0, 2, 4])) == .stops(try zone.at(6, 10, 14)))
        #expect(precipitation(rainyHours(from: start, count: 24, wet: [0, 3])) == .stopsAndReturns(
            try zone.at(6, 10, 10), from: try zone.at(6, 10, 12), until: try zone.at(6, 10, 13)))
    }

    @Test func backForAWhileWithAGapInside() throws {
        #expect(precipitation(rainyHours(from: start, count: 24, wet: [0, 3, 5])) == .stopsAndReturns(
            try zone.at(6, 10, 10), from: try zone.at(6, 10, 12), until: try zone.at(6, 10, 15)))
    }

    @Test func aSpellThatRunsPastMidnightHasNoEnd() throws {
        // Index 14 is 23:00, 15 is midnight.
        let past = rainyHours(from: start, count: 24, wet: [0, 13, 14, 15])
        #expect(precipitation(past) == .stopsThenReturns(try zone.at(6, 10, 10), at: try zone.at(6, 10, 22)))
        let upToMidnight = rainyHours(from: start, count: 24, wet: [0, 13, 14])
        #expect(precipitation(upToMidnight) == .stopsAndReturns(
            try zone.at(6, 10, 10), from: try zone.at(6, 10, 22), until: try zone.at(6, 11, 0)))
        let dataEnds = rainyHours(from: start, count: 14, wet: [0, 13])
        #expect(precipitation(dataEnds) == .stopsThenReturns(try zone.at(6, 10, 10), at: try zone.at(6, 10, 22)))
    }

    @Test func rainAgainTomorrowIsNotMentioned() throws {
        #expect(precipitation(rainyHours(from: start, count: 40, wet: [0, 20])) == .stops(try zone.at(6, 10, 10)))
    }

    @Test func howFarAheadTheStopIs() throws {
        func stop(afterHours count: Int) -> Outlook.Precipitation? {
            precipitation(rainyHours(from: start, count: 240, wet: Set(0..<count)))
        }
        // 05:00 and 06:00 tomorrow, then later days. Index 0 is 09:00.
        #expect(stop(afterHours: 20) == .stops(try zone.at(6, 11, 5)))
        #expect(stop(afterHours: 21) == .stopsTomorrow(try zone.at(6, 11, 6)))
        #expect(stop(afterHours: 48) == .stopsOn(try zone.at(6, 12, 9)))
        #expect(stop(afterHours: 6 * 24) == .stopsOn(try zone.at(6, 16, 9)))
        #expect(stop(afterHours: 7 * 24) == .staysWet)
    }

    @Test func rainThatReturnsIsOnlyToldOfToday() throws {
        // Stops at 02:00 or right at midnight, back in the morning.
        let night = rainyHours(from: start, count: 40, wet: Set(0..<17).union([24]))
        #expect(precipitation(night) == .stops(try zone.at(6, 11, 2)))
        let midnight = rainyHours(from: start, count: 40, wet: Set(0..<15).union([18]))
        #expect(precipitation(midnight) == .stops(try zone.at(6, 11)))
    }

    /// At 01:30 "03:00" means today's, so the coming night needs "tomorrow". From 06:00 on it does not.
    @Test func theComingNightIsTomorrowBeforeSix() throws {
        func stop(_ clock: Int, afterHours count: Int, headline: Headline? = nil) throws -> Outlook.Precipitation? {
            let now = try zone.at(6, 10, clock)
            let hours = rainyHours(from: now, count: 60, wet: Set(0..<count))
            return precipitation(hours, headline: headline, now: now)
        }
        func dry(_ clock: Int, forHours index: Int) throws -> Outlook.Precipitation? {
            let now = try zone.at(6, 10, clock)
            return precipitation(rainyHours(from: now, count: 60, wet: [index]), now: now)
        }
        let night = try zone.at(6, 11, 3)
        #expect(try stop(1, afterHours: 26) == .stopsTomorrow(night))
        #expect(try stop(5, afterHours: 22) == .stopsTomorrow(night))
        #expect(try stop(6, afterHours: 21) == .stops(night))
        #expect(try stop(1, afterHours: 2) == .stops(try zone.at(6, 10, 3)))
        #expect(try dry(5, forHours: 22) == .dryUntilTomorrow(night))
        #expect(try dry(6, forHours: 21) == .dryUntil(night))
        let clear = try observed(.clear, at: try zone.at(6, 10, 5))
        #expect(try stop(5, afterHours: 22, headline: clear) == nil)
    }

    @Test func aReturnUntilMidnightHasNoEndBeforeSix() throws {
        let night = try zone.at(6, 10, 2)
        // Index 20 is 22:00, 21 is 23:00.
        let hours = rainyHours(from: night, count: 40, wet: [0, 20, 21])
        #expect(precipitation(hours, now: night) == .stopsThenReturns(
            try zone.at(6, 10, 3), at: try zone.at(6, 10, 22)))
    }

    @Test func itStaysWetOnlyWithAWholeDayOfRainKnown() {
        #expect(precipitation(rainyHours(from: start, count: 24, wet: Set(0..<24))) == .staysWet)
        #expect(precipitation(rainyHours(from: start, count: 23, wet: Set(0..<23))) == nil)
        // The rain runs up to a missing hour.
        var gap = rainyHours(from: start, count: 40, wet: Set(0..<40))
        gap.remove(at: 24)
        #expect(precipitation(gap) == .staysWet)
        gap.remove(at: 23)
        #expect(precipitation(gap) == nil)
    }

    /// One dry hour does not end a spell, so a last known dry hour leaves the end open.
    @Test func aStopNeedsAKnownHourAfterTheDryOne() throws {
        #expect(precipitation(rainyHours(from: start, count: 3, wet: [0, 1])) == nil)
        #expect(precipitation(rainyHours(from: start, count: 4, wet: [0, 1])) == .stops(try zone.at(6, 10, 11)))
        #expect(precipitation(rainyHours(from: start, count: 31, wet: Set(0..<30))) == nil)
        var gap = rainyHours(from: start, count: 40, wet: [0, 1])
        gap.remove(at: 3)
        #expect(precipitation(gap) == nil)
        // The same for the end of the rain that returns.
        let back = rainyHours(from: start, count: 5, wet: [0, 3])
        #expect(precipitation(back) == .stopsThenReturns(try zone.at(6, 10, 10), at: try zone.at(6, 10, 12)))
    }

    /// What comes after a missing hour is not known to be wet, so the rain is not said to stay.
    @Test func nothingAboutTheEndPastAMissingHour() {
        var gap = rainyHours(from: start, count: 8, wet: [0, 1])
        gap.remove(at: 2)
        #expect(precipitation(gap) == nil)
        var dryLater = rainyHours(from: start, count: 60, wet: [0])
        dryLater.remove(at: 1)
        #expect(precipitation(dryLater) == nil)
    }

    @Test func dryUntilTheNextWetHour() throws {
        func dry(_ index: Int) -> Outlook.Precipitation? {
            precipitation(rainyHours(from: start, count: 240, wet: [index]))
        }
        #expect(dry(5) == .dryUntil(try zone.at(6, 10, 14)))
        #expect(dry(20) == .dryUntil(try zone.at(6, 11, 5)))
        #expect(dry(21) == .dryUntilTomorrow(try zone.at(6, 11, 6)))
        #expect(dry(48) == .dryUntilDay(try zone.at(6, 12, 9)))
        #expect(dry(6 * 24) == .dryUntilDay(try zone.at(6, 16, 9)))
        // Rain a week ahead leaves six whole days that are dry.
        #expect(dry(7 * 24) == .dryForDays(6))
        #expect(dry(8 * 24) == .dryForDays(7))
        #expect(dry(10_000) == .dryForDays(7))
    }

    @Test(arguments: [1, 2, 4, 5, 7])
    func countsOnlyWholeKnownDays(days: Int) {
        // 15 hours are left of 10 June from 09:00.
        #expect(precipitation(rainyHours(from: start, count: 15 + days * 24)) == .dryForDays(days))
        let short = precipitation(rainyHours(from: start, count: 15 + days * 24 - 1))
        #expect(short == (days > 1 ? .dryForDays(days - 1) : nil))
    }

    // MARK: Rain only the day tells

    /// Wet by its own values, on so many days after today.
    private func wetDay(_ ahead: Int, chance: Double = 0.47, amount: Double = 0.2) throws -> DayForecast {
        madeDay(try zone.at(6, 10 + ahead), condition: .drizzle, chance: chance, amount: amount)
    }

    /// As it came from the service: hardly any drizzle today, a little the day after tomorrow, but in none of its
    /// hours likely, and rain on the day after that.
    @Test func aDayThatIsWetAsAWholeEndsTheDryTime() throws {
        let hours = madeHours(from: start, count: 120) { index, date in
            switch index {
            case 53: madeHour(date, chance: 0.11, amount: 0.1)
            case 54: madeHour(date, chance: 0.13, amount: 0.1)
            case 72: madeHour(date, chance: 0.8, amount: 1)
            default: madeHour(date)
            }
        }
        #expect(outlook(hours)?.precipitation == .dryUntilDay(try zone.at(6, 13, 9)))
        let days = [try wetDay(0, chance: 0.51, amount: 0.01), try wetDay(2)]
        #expect(outlook(hours, days: days)?.precipitation == .dryUntilDay(try zone.at(6, 12)))
        #expect(outlook(hours, days: days)?.sentences(format("en_GB")).first == "Dry until Friday.")
    }

    @Test(arguments: [(0.29, 0.2, false), (0.3, 0.09, false), (0.3, 0.1, true)])
    func aDayIsWetFromBothThresholds(chance: Double, amount: Double, isWet: Bool) throws {
        let days = [try wetDay(1, chance: chance, amount: amount)]
        #expect(outlook(rainyHours(from: start, count: 63), days: days)?.precipitation
            == (isWet ? .dryUntilTomorrow(try zone.at(6, 11)) : .dryForDays(2)))
    }

    @Test func theDayLeavesTheHoursTheirWord() throws {
        // An hour of the same day, or one before it, says more.
        let days = [try wetDay(1), try wetDay(3)]
        #expect(outlook(rainyHours(from: start, count: 60, wet: [17]), days: days)?.precipitation
            == .dryUntil(try zone.at(6, 11, 2)))
        #expect(outlook(rainyHours(from: start, count: 60, wet: [4]), days: days)?.precipitation
            == .dryUntil(try zone.at(6, 10, 13)))
        #expect(outlook(rainyHours(from: start, count: 60, wet: [0]), days: days)?.precipitation
            == .stops(try zone.at(6, 10, 10)))
        // What today brought may have fallen already.
        #expect(outlook(rainyHours(from: start, count: 39), days: [try wetDay(0)])?.precipitation == .dryForDays(1))
    }

    @Test func aWetDayIsOnlyNamedWhenTheHoursReachItAndTheWeekHasNoOtherOfItsName() throws {
        #expect(outlook(rainyHours(from: start, count: 39), days: [try wetDay(4)])?.precipitation == .dryForDays(1))
        #expect(outlook(rainyHours(from: start, count: 39), days: [try wetDay(2)])?.precipitation
            == .dryUntilDay(try zone.at(6, 12)))
        #expect(outlook(rainyHours(from: start, count: 240), days: [try wetDay(7)])?.precipitation == .dryForDays(6))
    }

    @Test func neverDryPastAMissingHour() throws {
        var hours = rainyHours(from: start, count: 60, wet: [30])
        hours.remove(at: 20)
        #expect(precipitation(hours) == nil)
        hours = rainyHours(from: start, count: 60)
        hours.remove(at: 45)
        #expect(precipitation(hours) == .dryForDays(1))
    }

    @Test func nothingWithoutTheRunningHour() throws {
        #expect(precipitation(rainyHours(from: try zone.at(6, 10, 10), count: 30, wet: [3])) == nil)
        #expect(precipitation([]) == nil)
        #expect(outlook([]) == nil)
    }

    @Test func unsortedAndDoubledHours() throws {
        let hours = rainyHours(from: start, count: 30, wet: [4])
        // The later double is wet all the way and loses against the first one given.
        let doubled = hours.reversed() + rainyHours(from: start, count: 30, wet: Set(0..<30))
        #expect(precipitation(Array(doubled)) == .dryUntil(try zone.at(6, 10, 13)))
    }

    // MARK: Observation

    @Test func observedRainInADryHour() throws {
        let hours = rainyHours(from: start, count: 30, wet: [4])
        #expect(precipitation(hours, headline: try observed(.rain, at: now)) == nil)
        #expect(precipitation(hours, headline: try observed(.cloudy, at: now)) == .dryUntil(try zone.at(6, 10, 13)))
    }

    @Test func observedDryInAWetHour() throws {
        let dry = try observed(.cloudy, at: now)
        let hours = rainyHours(from: start, count: 30, wet: [0])
        #expect(precipitation(hours, headline: dry) == .showersPossible(until: try zone.at(6, 10, 10)))
        let long = rainyHours(from: start, count: 40, wet: Set(0..<30))
        #expect(precipitation(long, headline: dry) == nil)
        #expect(precipitation(hours, headline: try observed(.snow, at: now)) == .stops(try zone.at(6, 10, 10)))
    }

    /// An hour can carry rain as its condition while it stays under the thresholds.
    @Test func noDryPromiseUnderAWetHeadlineFromTheHour() throws {
        let hours = madeHours(from: start, count: 60) {
            $0 == 0 ? madeHour($1, condition: .rain, chance: 0.6, amount: 0.09) : madeHour($1)
        }
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: now, current: nil,
            hours: Expiring(hours, expires: now.addingTimeInterval(60)), days: nil, warnings: nil)
        let headline = try #require(forecast.headline(at: now))
        #expect(headline.condition == .rain)
        #expect(precipitation(hours, headline: headline) == nil)
    }

    @Test func anUnknownObservationDoesNotSayItIsDry() throws {
        let hours = rainyHours(from: start, count: 30, wet: [0])
        let unknown = try observed(.unknown, at: now)
        #expect(precipitation(hours, headline: unknown) == .stops(try zone.at(6, 10, 10)))
    }

    @Test func aHeadlineFromTheHourIsNoObservation() throws {
        let hours = rainyHours(from: start, count: 30, wet: [0])
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: now, current: nil,
            hours: Expiring(hours, expires: now.addingTimeInterval(60)), days: nil, warnings: nil)
        let headline = try #require(forecast.headline(at: now))
        #expect(precipitation(hours, headline: headline) == .stops(try zone.at(6, 10, 10)))
    }

    // MARK: Temperature

    private func temperature(
        _ hours: [HourForecast], days: [DayForecast] = [], headline: Headline? = nil, now: Date? = nil
    ) -> Outlook.Temperature? {
        outlook(hours, days: days, headline: headline, now: now)?.temperature
    }

    @Test func warmestOnlyWithMoreThanTwoDegrees() throws {
        // 14:00 and 15:00 are equally warm, the first is named.
        func hours(_ top: Double) -> [HourForecast] {
            rainyHours(from: start, count: 15) { $0 == 5 || $0 == 6 ? top : 10 }
        }
        #expect(temperature(hours(12)) == .midnight(10))
        #expect(temperature(hours(13)) == .warmest(try zone.at(6, 10, 14)))
        // The observed temperature counts before the running hour's.
        #expect(temperature(hours(13), headline: try observed(.clear, temperature: 11, at: now)) == .midnight(10))
    }

    /// 11.6 and 14.4 show as 12 and 14; 10.4 and 12.5 as 10 and 13.
    @Test func warmestComparesWholeDegrees() throws {
        func hours(_ now: Double, _ later: Double) -> [HourForecast] {
            rainyHours(from: start, count: 15) { $0 == 5 ? later : now }
        }
        #expect(temperature(hours(11.6, 14.4)) == .midnight(11.6))
        #expect(temperature(hours(10.4, 12.5)) == .warmest(try zone.at(6, 10, 14)))
    }

    @Test(arguments: [(14.1, 16.1), (18.3, 20.3)])
    func exactlyTwoDegreesInFractions(now: Double, later: Double) {
        let hours = rainyHours(from: start, count: 15) { $0 == 5 ? later : now }
        #expect(temperature(hours) == .midnight(now))
    }

    /// The last hour of today begins at 23:00 and is warmer than the one at midnight.
    @Test func midnightHasItsOwnTemperature() {
        #expect(temperature(rainyHours(from: start, count: 16) { 30 - Double($0) }) == .midnight(15))
        // Where nothing is known of it, the last hour of today stands for it.
        #expect(temperature(rainyHours(from: start, count: 15) { 30 - Double($0) }) == .midnight(16))
    }

    @Test func nothingWhenTheRestOfTodayIsMissing() {
        #expect(temperature(rainyHours(from: start, count: 14) { $0 == 5 ? 20 : 10 }) == nil)
    }

    @Test func tomorrowFromSixInTheEvening() throws {
        let hours = rainyHours(from: start, count: 39) { $0 == 20 ? 24 : 10 }
        #expect(temperature(hours, now: try zone.at(6, 10, 17, 59)) == .midnight(10))
        #expect(temperature(hours, now: try zone.at(6, 10, 18)) == .tomorrow(high: 24))
        // As in real data the list starts with today.
        let days = [
            dayWithHigh(try zone.at(6, 10), 31), dayWithHigh(try zone.at(6, 11), 30),
            dayWithHigh(try zone.at(6, 12), 29),
        ]
        #expect(temperature(hours, days: days, now: try zone.at(6, 10, 18)) == .tomorrow(high: 30))
        #expect(temperature(Array(hours.dropLast()), now: try zone.at(6, 10, 18)) == nil)
    }

    // MARK: Clock changes and other places

    @Test(arguments: [(3, 28, 23), (10, 24, 25)])
    func daysWithOtherLengths(month: Int, day: Int, length: Int) throws {
        let evening = try zone.at(month, day, 20)
        // Four hours are left of this evening, then comes the short or long day.
        let whole = rainyHours(from: evening, count: 4 + length) { $0 == 4 ? 15 : 5 }
        let result = try #require(outlook(whole, now: evening))
        #expect(result.precipitation == .dryForDays(1))
        #expect(result.temperature == .tomorrow(high: 15))
        #expect(outlook(Array(whole.dropLast()), now: evening) == nil)
    }

    /// Lord Howe Island moves its clocks by half an hour, so 4 October lasts 23.5 hours.
    @Test func tomorrowIsCompleteOnADayOfHalfAnHourLess() throws {
        let island = try TestZone("Australia/Lord_Howe")
        let evening = try island.at(10, 3, 19, 30)
        let hours = rainyHours(from: evening, count: 40)
        #expect(outlook(hours, now: evening, in: island)?.temperature == .tomorrow(high: 10))
        // 4 October has its last hour at index 27.
        #expect(outlook(Array(hours.prefix(27)), now: evening, in: island)?.temperature == nil)
    }

    @Test func theNightOfTheClockChangeHasNoGap() throws {
        let evening = try zone.at(3, 28, 22)
        let hours = rainyHours(from: evening, count: 12, wet: [4])
        #expect(precipitation(hours, now: evening) == .dryUntil(try zone.at(3, 29, 3)))
        #expect(try #require(outlook(hours, now: evening)).text(format("en_GB")) == "Dry until 03:00.")
    }

    /// Where the clocks jump at midnight, that day begins at 01:00. The next days are still a whole day away each.
    @Test(arguments: [
        ("Africa/Cairo", 4, 24), ("America/Havana", 3, 8), ("America/Santiago", 9, 6), ("Asia/Beirut", 3, 29),
    ])
    func daysAheadOfADayWithoutMidnight(identifier: String, month: Int, day: Int) throws {
        let place = try TestZone(identifier)
        let noon = try place.at(month, day, 13)
        #expect(place.clock(LocalHours.calendar(place.timeZone).startOfDay(for: noon)) == 1)
        /// Index 0 is 13:00.
        func told(wet: Set<Int>) -> Outlook.Precipitation? {
            precipitation(rainyHours(from: noon, count: 240, wet: wet), now: noon, in: place)
        }
        #expect(told(wet: Set(0..<23)) == .stopsTomorrow(try place.at(month, day + 1, 12)))
        #expect(told(wet: Set(0..<47)) == .stopsOn(try place.at(month, day + 2, 12)))
        #expect(told(wet: Set(0..<(7 * 24))) == .staysWet)
        #expect(told(wet: [38]) == .dryUntilDay(try place.at(month, day + 2, 3)))
        #expect(told(wet: [47]) == .dryUntilDay(try place.at(month, day + 2, 12)))
        // Back at 02:00 tomorrow, which is not today's rain.
        #expect(told(wet: [0, 13]) == .stops(try place.at(month, day, 14)))
    }

    @Test func daysAreThoseOfThePlace() throws {
        let sydney = try TestZone("Australia/Sydney")
        let morning = try sydney.at(6, 10, 9)
        let hours = rainyHours(from: morning, count: 100, wet: [48])
        #expect(precipitation(hours, now: morning, in: sydney) == .dryUntilDay(try sydney.at(6, 12, 9)))
        let text = try #require(outlook(hours, now: morning, in: sydney)).text(format("en_GB"))
        #expect(text == "Dry until Friday. 10° by midnight.")
    }
}
