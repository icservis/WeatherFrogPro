import Foundation
import Testing
@testable import WeatherFrogKit

/// Without carrying on after the expiry, which `carry: 0` switches off. For that see `WidgetCarryTests`.
struct WidgetTimelineTests {
    private static let minute: TimeInterval = 60

    /// A forecast made at `now`, with lifetimes in minutes from then. The current weather is unlike the hours.
    private func made(
        _ hours: [HourForecast], at now: Date, current: Double? = nil, hoursLast: Double = 60, days: Double? = nil,
        warnings: Double? = nil, currentTemperature: Double = 20
    ) throws -> Forecast {
        func expires(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * Self.minute) }
        let weather = CurrentWeather(
            date: now, condition: .cloudy, symbolName: "cloud", isDaylight: true, temperature: currentTemperature,
            feelsLike: 10, dewPoint: 5, humidity: 0.5, pressure: 1000, cloudCover: 1, visibility: 1000, uvIndex: 0,
            wind: Wind(speed: 1, gust: nil, direction: 0))
        let warning = OfficialWarning(
            agency: "Agency", summary: "Wind", region: nil, severity: .minor, detailsURL: URL(filePath: "/warning"))
        return Forecast(
            place: try Places.prague(), fetchedAt: now,
            current: current.map { Expiring(weather, expires: expires($0)) },
            hours: Expiring(hours, expires: expires(hoursLast)),
            days: days.map { Expiring([madeDay(now)], expires: expires($0)) },
            warnings: warnings.map {
                Expiring(WarningReport(coverage: .available, warnings: [warning]), expires: expires($0))
            })
    }

    private func place(_ zone: TestZone) throws -> Place {
        try #require(Place(town: Town(
            id: 1, name: "Town", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: 14, timeZoneIdentifier: zone.timeZone.identifier, population: 1)))
    }

    private func minutes(_ timeline: WidgetTimeline, from now: Date) -> [Int] {
        timeline.entries.map { Int($0.date.timeIntervalSince(now) / Self.minute) }
    }

    @Test func everyFullHourAndTheEndHaveAnEntry() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9, 41)
        let forecast = try made(madeHours(from: try zone.at(6, 12, 9), count: 48), at: now, hoursLast: 150)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)

        #expect(minutes(timeline, from: now) == [0, 19, 79, 139, 150])
        #expect(timeline.entries.dropLast().allSatisfy { $0.forecast != nil })
        #expect(timeline.entries.last?.forecast == nil)
        #expect(timeline.reload == now.addingTimeInterval(140 * Self.minute))
    }

    @Test func onAFullHourThereIsOneEntryNow() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let timeline = WidgetTimeline(
            place: try place(zone), forecast: try made(madeHours(from: now, count: 5), at: now), now: now, failures: 0,
            carry: 0)
        #expect(minutes(timeline, from: now) == [0, 60])
    }

    /// Whichever part goes first, no entry holds one that has expired.
    @Test(arguments: [(10.0, 20.0, 30.0), (30, 20, 10), (20, 30, 10), (10, 30, 20), (90, 90, 90), (45, 45, 45)])
    func expiredPartsAreNeverHandedOver(current: Double, days: Double, warnings: Double) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let forecast = try made(
            madeHours(from: now, count: 5), at: now, current: current, hoursLast: 45, days: days, warnings: warnings)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)

        #expect(minutes(timeline, from: now) == Set([0, 45] + [current, days, warnings].map(Int.init)).filter { $0 <= 45 }.sorted())
        for entry in timeline.entries {
            let isOver = entry.date >= now.addingTimeInterval(45 * Self.minute)
            #expect((entry.forecast == nil) == isOver)
            #expect(entry.forecast == entry.forecast?.unexpired(at: entry.date))
        }
    }

    @Test func partsWhoseEndChangesNothingGetNoEntry() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let forecast = try made(madeHours(from: now, count: 5), at: now, hoursLast: 45)
        let quiet = Forecast(
            place: forecast.place, fetchedAt: now, current: nil, hours: forecast.hours, days: nil,
            warnings: Expiring(
                WarningReport(coverage: .available, warnings: []), expires: now.addingTimeInterval(30 * Self.minute)))
        #expect(minutes(WidgetTimeline(
            place: try place(zone), forecast: quiet, now: now, failures: 0, carry: 0), from: now) == [0, 45])
    }

    /// An hour that seems to say the same can still make another picture, so the current weather goes when it expires.
    @Test(arguments: [
        // Another figure in Fahrenheit, another sky, another symbol, another condition, night, and no difference.
        madeHour(.distantPast, temperature: 19.6), madeHour(.distantPast, temperature: 20, symbol: "sun.max"),
        madeHour(.distantPast, temperature: 20, condition: .fog),
        madeHour(.distantPast, temperature: 20, daylight: false),
        madeHour(.distantPast, temperature: 20, chance: 0.6, amount: 0.5), madeHour(.distantPast, temperature: 20),
    ])
    func currentWeatherNeverOutlivesItsExpiry(hour: HourForecast) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let hours = madeHours(from: now, count: 5) {
            madeHour(
                $1, temperature: hour.temperature, condition: hour.condition, symbol: hour.symbolName,
                daylight: hour.isDaylight, chance: hour.precipitationChance, amount: hour.precipitationAmount)
        }
        let forecast = try made(hours, at: now, current: 10, currentTemperature: 20.4)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)
        #expect(minutes(timeline, from: now) == [0, 10, 60])
        #expect(timeline.entries.map { $0.forecast?.current != nil } == [true, false, false])
    }

    /// The widget says what is valid then: in Fahrenheit, under the sky and with the outlook of the hour.
    @Test func afterTheExpiryTheHourIsShown() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        func shown(_ current: Double, _ hours: [HourForecast], _ locale: String) throws -> [WidgetWeather] {
            let forecast = try made(hours, at: now, current: 10, currentTemperature: current)
            return WidgetTimeline(
                place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0).entries.compactMap {
                entry in
                entry.forecast.flatMap {
                    WidgetWeather(forecast: $0, now: entry.date, timeZone: zone.timeZone, format: format(locale))
                }
            }
        }
        let cool = madeHours(from: now, count: 48) { madeHour($1, temperature: 19.6) }
        #expect(try shown(20.4, cool, "en_US").map(\.temperature) == ["69°", "67°"])
        let warm = madeHours(from: now, count: 48) { madeHour($1, temperature: 29.6) }
        #expect(try shown(30.4, warm, "en_GB").map(\.scenery.backdrop) == [.heat, .cloud])
        let wet = madeHours(from: now, count: 48) { madeHour($1, chance: 0.6, amount: $0 < 2 ? 0.5 : 0) }
        #expect(try shown(10, wet, "en_GB").map(\.sentences.first)
            == ["Showers possible until 11:00.", "Stops at 11:00."])
    }

    @Test func nothingLeftIsOneEntryWithoutAForecast() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let hours = madeHours(from: now, count: 5)
        let over = try made(hours, at: now, hoursLast: 0)
        for forecast in [nil, over, try made([], at: now)] {
            let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 1, carry: 0)
            #expect(timeline.entries.allSatisfy { $0.forecast == nil })
            #expect(timeline.entries.first?.date == now)
            #expect(timeline.reload == now.addingTimeInterval(30 * Self.minute))
        }
    }

    @Test func oneHourLeft() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9, 10)
        let forecast = try made(madeHours(from: try zone.at(6, 12, 9), count: 1), at: now, hoursLast: 120)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)
        // After the only hour nothing is known, though the forecast is still valid.
        #expect(minutes(timeline, from: now) == [0, 50, 120])
        #expect(timeline.entries.map { $0.forecast != nil } == [true, false, false])
    }

    @Test func aMissingHourIsSleptThrough() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let hours = madeHours(from: now, count: 5).enumerated().filter { $0.offset != 1 }.map(\.element)
        let timeline = WidgetTimeline(
            place: try place(zone), forecast: try made(hours, at: now, hoursLast: 180), now: now, failures: 0, carry: 0)
        #expect(minutes(timeline, from: now) == [0, 60, 120, 180])
        #expect(timeline.entries.map { $0.forecast != nil } == [true, false, true, false])
    }

    /// Half an hour off, a quarter off, and both nights on which the clocks change.
    @Test(arguments: [
        ("Asia/Kolkata", 6, 12), ("Asia/Kathmandu", 6, 12), ("Pacific/Kiritimati", 6, 12), ("Pacific/Pago_Pago", 6, 12),
        ("Europe/Prague", 3, 29), ("Europe/Prague", 10, 25),
    ])
    func fullHoursAreThoseOfThePlace(zone identifier: String, month: Int, day: Int) throws {
        let zone = try TestZone(identifier)
        let midnight = try zone.at(month, day)
        let now = midnight.addingTimeInterval(5 * Self.minute)
        let end = try zone.at(month, day + 1)
        let length = Int(end.timeIntervalSince(midnight) / 3600)
        let forecast = try made(
            madeHours(from: midnight, count: 48), at: now, hoursLast: end.timeIntervalSince(now) / Self.minute)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)

        // One now, one at each later hour of the day, and the end at the next midnight.
        #expect(timeline.entries.count == length + 1)
        let calendar = LocalHours.calendar(zone.timeZone)
        #expect(timeline.entries.dropFirst().allSatisfy { calendar.component(.minute, from: $0.date) == 0 })
        #expect(timeline.entries.last?.date == end)
    }

    /// Hours that begin at half past still leave a new day at midnight, and with it another "tomorrow".
    @Test func aNewDayHasAnEntryWhereverTheHoursBegin() throws {
        let zone = try TestZone("Asia/Kolkata")
        let now = try zone.at(6, 12, 23, 40)
        let made = try made(madeHours(from: try zone.at(6, 12, 23, 30), count: 48), at: now)
        let forecast = Forecast(
            place: made.place, fetchedAt: now, current: nil, hours: made.hours,
            days: Expiring(try (12...16).map { madeDay(try zone.at(6, $0)) }, expires: now + 7200), warnings: nil)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0, carry: 0)
        #expect(minutes(timeline, from: now) == [0, 20, 50, 60])
        let days = timeline.entries.map { entry in
            entry.forecast.flatMap {
                WidgetWeather(forecast: $0, now: entry.date, timeZone: timeline.timeZone, format: format("en_GB"))
            }?.days.map(\.name)
        }
        #expect(days == [["Sat", "Sun", "Mon", "Tue"], ["Sun", "Mon", "Tue"], ["Sun", "Mon", "Tue"], nil])
    }

    /// The zone of a place without a town comes from its days, and stays when they expire before the hours.
    @Test func theHoursKeepTheirZoneWhenTheDaysExpire() throws {
        let zone = try TestZone("Asia/Kolkata")
        let now = try zone.at(6, 12, 9)
        let made = try made(madeHours(from: now, count: 48), at: now)
        let forecast = Forecast(
            place: made.place, fetchedAt: now, current: nil, hours: made.hours,
            days: Expiring([madeDay(try zone.at(6, 12))], expires: now + 600), warnings: nil)
        let pin = Place(
            kind: .pin(id: UUID(), name: nil, near: nil),
            coordinate: try #require(Coordinate(latitude: 28.6, longitude: 77.2)))
        let timeline = WidgetTimeline(place: pin, forecast: forecast, now: now, failures: 0, carry: 0)
        #expect(minutes(timeline, from: now) == [0, 10, 60])
        #expect(timeline.timeZone.secondsFromGMT(for: now) == 19800)
        #expect(timeline.entries[1].forecast?.days == nil)
    }

    // MARK: The next reload

    @Test(arguments: [(60.0, 50.0), (26, 16), (25, 15), (20, 15), (5, 15)])
    func theReloadComesBeforeTheExpiryButNotTooSoon(hoursLast: Double, reload: Double) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let forecast = try made(madeHours(from: now, count: 9), at: now, hoursLast: hoursLast)
        #expect(WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0).reload
            == now.addingTimeInterval(reload * Self.minute))
    }

    @Test(arguments: [(60.0, 60.0), (5, 15)])
    func switchedOffTheReloadWaitsForTheExpiry(hoursLast: Double, reload: Double) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let forecast = try made(madeHours(from: now, count: 9), at: now, hoursLast: hoursLast)
        #expect(WidgetTimeline(
            place: try place(zone), forecast: forecast, now: now, failures: 0, mayAskBeforeExpiry: false).reload
            == now.addingTimeInterval(reload * Self.minute))
        #expect(WidgetTimeline.need(at: now, mayAskBeforeExpiry: false) == .hours)
        #expect(WidgetTimeline.isAnswered(by: forecast, isNew: false, at: now, mayAskBeforeExpiry: false))
    }

    @Test func theSwitchIsOn() {
        #expect(WidgetTimeline.mayAskBeforeExpiry)
        // A reload cannot come sooner than after the shortest pause, so the hours have to last until then.
        let now = Date(timeIntervalSinceReferenceDate: 0)
        #expect(WidgetTimeline.need(at: now) == .hoursValid(at: now + 15 * Self.minute))
    }

    @Test(arguments: zip(1...4, [30.0, 60, 60, 60]))
    func failuresMakeThePauseLonger(failures: Int, pause: Double) throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        let rest = try made(madeHours(from: now, count: 9), at: now, hoursLast: 5)
        let timeline = WidgetTimeline(place: try place(zone), forecast: rest, now: now, failures: failures, carry: 0)
        #expect(timeline.reload == now.addingTimeInterval(pause * Self.minute))
        // The rest is still shown for as long as it is valid.
        #expect(minutes(timeline, from: now) == [0, 5])
    }

    @Test func aLongRowOfFailuresDoesNotOverflow() throws {
        let zone = try TestZone("Europe/Prague")
        let now = Date(timeIntervalSinceReferenceDate: 0)
        #expect(WidgetTimeline(place: try place(zone), forecast: nil, now: now, failures: .max).reload
            == now.addingTimeInterval(WidgetTimeline.longestPause))
    }

    /// Whatever is asked for lasts at least until the next reload, so the frog does not doze off in between.
    @Test func anAnsweredNeedOutlastsThePause() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9)
        for hoursLast in stride(from: 1.0, through: 90, by: 1) {
            let forecast = try made(madeHours(from: now, count: 9), at: now, hoursLast: hoursLast)
            #expect(WidgetTimeline.isAnswered(by: forecast, isNew: true, at: now))
            guard WidgetTimeline.isAnswered(by: forecast, isNew: false, at: now) else { continue }
            let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0)
            #expect(try timeline.reload < #require(forecast.hours?.expires))
        }
    }
}

/// What one widget does from reload to reload: ask, count, make a timeline, sleep until the next reload.
struct WidgetReloadTests {
    /// Hands back its last answer for as long as that has not expired, as a cache does.
    private actor CachingSource: WeatherSource {
        private let clock: TestClock
        private var last: Forecast?
        init(_ clock: TestClock) { self.clock = clock }

        func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
            if let last, last.hasHours(at: clock.now) { return last }
            let fresh = Forecast.sample(at: place, date: clock.now, lifetime: 3600)
            last = fresh
            return fresh
        }

        func credit() async throws(ForecastError) -> WeatherCredit? { nil }
    }

    /// Answers once and then never again.
    private actor OneAnswer: WeatherSource {
        private let clock: TestClock
        private var hasAnswered = false
        init(_ clock: TestClock) { self.clock = clock }

        func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
            if hasAnswered { throw .unavailable(detail: "Broken") }
            hasAnswered = true
            return .sample(at: place, date: clock.now, lifetime: 3600)
        }

        func credit() async throws(ForecastError) -> WeatherCredit? { nil }
    }

    /// The minutes at which it is reloaded, how many failures it counts, and how long it sleeps before the next one.
    private func reloads(
        _ count: Int, _ source: any WeatherSource, _ clock: TestClock, carry: TimeInterval = 0
    ) async throws -> [(minute: Int, failures: Int, asleep: Int)] {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory, keep: carry)
        let provider = ForecastProvider(source: source, store: store, now: { clock.now })
        let place = Place(kind: .here(near: nil), coordinate: try Places.prague())
        let start = clock.now
        var failures = WidgetFailures()
        var reloads: [(Int, Int, Int)] = []
        for _ in 0..<count {
            let now = clock.now
            let answer = try? await provider.forecast(at: place.coordinate, needing: WidgetTimeline.need(at: now))
            let isNew = await provider.hasJustAnswered(at: place.coordinate)
            failures.note(isAnswered: WidgetTimeline.isAnswered(by: answer, isNew: isNew, at: now), at: now)
            let forecast = await provider.lastForecast(at: place, after: answer)
            let timeline = WidgetTimeline(
                place: place, forecast: forecast, now: now, failures: failures.count, carry: carry)
            let end = try #require(timeline.entries.last)
            let asleep = end.forecast == nil ? max(0, timeline.reload.timeIntervalSince(end.date)) : 0
            reloads.append((Int(now.timeIntervalSince(start) / 60), failures.count, Int(asleep / 60)))
            clock.advance(by: timeline.reload.timeIntervalSince(now))
        }
        return reloads
    }

    @Test func aNewForecastComesBeforeTheOldOneExpires() async throws {
        let clock = TestClock(), source = FakeSource(clock: clock)
        let reloads = try await reloads(4, source, clock)
        #expect(reloads.map(\.minute) == [0, 50, 100, 150])
        #expect(reloads.allSatisfy { $0.failures == 0 && $0.asleep == 0 })
        #expect(await source.calls == 4)
    }

    /// The service answers every time, but its hours are short-lived. That is no failure.
    @Test func aShortLivedAnswerIsNoFailure() async throws {
        let clock = TestClock(), source = FakeSource(clock: clock)
        await source.setLifetime(14 * 60)
        let reloads = try await reloads(4, source, clock)
        #expect(reloads.map(\.minute) == [0, 15, 30, 45])
        #expect(reloads.allSatisfy { $0.failures == 0 && $0.asleep == 1 })
    }

    /// Asked early, the service may hand back the old forecast. The next question follows soon after its end.
    @Test func theOldForecastOnceMoreIsNoFailure() async throws {
        let clock = TestClock()
        let reloads = try await reloads(5, CachingSource(clock), clock)
        #expect(reloads.map(\.minute) == [0, 50, 65, 115, 130])
        #expect(reloads.map(\.asleep) == [0, 5, 0, 5, 0])
        #expect(reloads.allSatisfy { $0.failures == 0 })
    }

    @Test func aServiceThatFailsIsLeftAloneForLonger() async throws {
        let clock = TestClock(), source = FakeSource(clock: clock)
        await source.fail(with: .unavailable(detail: "Broken"))
        let reloads = try await reloads(5, source, clock)
        #expect(reloads.map(\.failures) == [1, 2, 3, 4, 5])
        #expect(reloads.map(\.minute) == [0, 30, 90, 150, 210])
    }

    /// One answer in the evening and none after it. The service is asked as often as before, but the frog sleeps only
    /// after twelve hours.
    @Test(arguments: [(0.0, 20, 60), (WidgetTimeline.carry, 0, 0)])
    func aNightWithoutAnswers(carry: TimeInterval, asleepAtFirst: Int, asleepLater: Int) async throws {
        let clock = TestClock()
        let reloads = try await reloads(14, OneAnswer(clock), clock, carry: carry)
        #expect(reloads.map(\.minute) == [0, 50] + (0...11).map { 80 + $0 * 60 })
        #expect(reloads.map(\.failures) == Array(0...13))
        #expect(reloads.map(\.asleep)
            == [0, asleepAtFirst] + Array(repeating: asleepLater, count: 10) + [carry > 0 ? 20 : 60, 60])
    }
}

struct WidgetFailuresTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func countsFailuresInARowAndForgetsThemAfterASuccess() {
        var failures = WidgetFailures()
        for index in 1...3 {
            failures.note(isAnswered: false, at: start + Double(index) * 1800)
            #expect(failures.count == index)
        }
        failures.note(isAnswered: true, at: start + 9000)
        #expect(failures.count == 0)
    }

    @Test func widgetsSideBySideFailOnce() {
        var failures = WidgetFailures()
        for seconds in [0.0, 1, 299] { failures.note(isAnswered: false, at: start + seconds) }
        #expect(failures.count == 1)
        failures.note(isAnswered: false, at: start + 300)
        #expect(failures.count == 2)
        // A clock that was put back.
        failures.note(isAnswered: false, at: start - 5000)
        #expect(failures.count == 3)
    }

    @Test func theCountIsKeptInAFile() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "failures.json")
        #expect(WidgetFailures.note(isAnswered: false, at: start, in: file) == 1)
        #expect(WidgetFailures.note(isAnswered: false, at: start + 1800, in: file) == 2)
        try Data("rubbish".utf8).write(to: file)
        #expect(WidgetFailures.note(isAnswered: false, at: start + 3600, in: file) == 1)
        #expect(WidgetFailures.note(isAnswered: true, at: start + 5400, in: file) == 0)
        #expect(WidgetFailures.note(isAnswered: false, at: start + 7200, in: file) == 1)
    }
}
