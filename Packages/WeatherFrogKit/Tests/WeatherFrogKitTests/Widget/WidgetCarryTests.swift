import Foundation
import Testing
@testable import WeatherFrogKit

/// A widget that goes on with the last forecast when no new one comes, as in a night without a reload.
struct WidgetCarryTests {
    private static let minute: TimeInterval = 60
    private static let hour: TimeInterval = 3600

    private let prague: TestZone

    init() throws {
        prague = try TestZone("Europe/Prague")
    }

    /// Made at `now` for the hours from `start` on and ten days. Each hour is a tenth of a degree warmer than the one
    /// before, the high of each day is its day of the month. What is measured and the warning are unlike the rest and
    /// last for five minutes, hours and days for sixty.
    private func made(
        at now: Date, from start: Date, in zone: TestZone, wet: Set<Int> = [], hoursLast: Double = 60,
        daysLast: Double = 60
    ) throws -> Forecast {
        func expires(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * Self.minute) }
        let calendar = LocalHours.calendar(zone.timeZone)
        let today = calendar.startOfDay(for: now)
        let days = try (0..<10).map { index in
            let day = try #require(calendar.date(byAdding: .day, value: index, to: today))
            return dayWithHigh(day, Double(calendar.component(.day, from: day)), low: -20)
        }
        let current = CurrentWeather(
            date: now, condition: .thunderstorm, symbolName: "cloud.bolt", isDaylight: true, temperature: 35,
            feelsLike: 35, dewPoint: 5, humidity: 0.5, pressure: 1000, cloudCover: 1, visibility: 1000, uvIndex: 0,
            wind: Wind(speed: 1, gust: nil, direction: 0))
        let warning = OfficialWarning(
            agency: "Agency", summary: "Storm", region: nil, severity: .minor, detailsURL: URL(filePath: "/warning"))
        return Forecast(
            place: try Places.prague(), fetchedAt: now, current: Expiring(current, expires: expires(5)),
            hours: Expiring(
                madeHours(from: start, count: 225) { index, date in
                    madeHour(
                        date, temperature: Double(index) / 10, condition: index % 2 == 0 ? .clear : .fog,
                        daylight: false, chance: wet.contains(index) ? 0.8 : 0, amount: wet.contains(index) ? 1 : 0)
                },
                expires: expires(hoursLast)),
            days: Expiring(days, expires: expires(daysLast)),
            warnings: Expiring(WarningReport(coverage: .available, warnings: [warning]), expires: expires(5)))
    }

    private func inPrague(at now: Date) throws -> Forecast {
        let hour = LocalHours.calendar(prague.timeZone).dateInterval(of: .hour, for: now)
        return try made(at: now, from: try #require(hour?.start), in: prague)
    }

    private func place(_ zone: TestZone) throws -> Place {
        try #require(Place(town: Town(
            id: 1, name: "Town", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: 14, timeZoneIdentifier: zone.timeZone.identifier, population: 1)))
    }

    private func minutes(_ timeline: WidgetTimeline, from now: Date) -> [Int] {
        timeline.entries.map { Int($0.date.timeIntervalSince(now) / Self.minute) }
    }

    /// What the system shows at a time, drawn from the entry of that time as the widget does it.
    private func weather(_ timeline: WidgetTimeline, at date: Date) -> WidgetWeather? {
        let entry = timeline.entries.last { $0.date <= date }
        return entry.flatMap { entry in
            entry.forecast.flatMap {
                WidgetWeather(forecast: $0, now: entry.date, timeZone: timeline.timeZone, format: format("en_GB"))
            }
        }
    }

    // MARK: The night

    @Test func theNightHasAnEntryForEveryHour() throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try made(at: now, from: try prague.at(6, 12, 23), in: prague)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)

        // Now, the end of what is measured, midnight, the expiry at 00:24, 1:00 to 11:00, and the end at 11:24.
        #expect(minutes(timeline, from: now) == [0, 5, 36, 60] + (1...11).map { 36 + $0 * 60 } + [720])
        #expect(timeline.entries.dropLast().allSatisfy { $0.forecast != nil })
        #expect(timeline.entries.last == .init(date: try prague.at(6, 13, 11, 24), forecast: nil, madeAt: nil))
        // The time it was made is told from the expiry on, and not before.
        #expect(timeline.entries.map(\.madeAt) == [nil, nil, nil] + Array(repeating: now, count: 12) + [nil])
    }

    /// Looked at at 23:24, 0:24 and so on to 10:24.
    @Test func everyLookFindsItsOwnHourAndDay() throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try made(at: now, from: try prague.at(6, 12, 23), in: prague)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)

        for index in 0..<12 {
            let look = now.addingTimeInterval(Double(index) * Self.hour + 6 * Self.minute)
            let weather = try #require(weather(timeline, at: look))
            #expect(weather.condition == (index % 2 == 0 ? .clear : .fog), "\(index)")
            #expect(weather.sky.isFogged == (index % 2 == 1))
            #expect(weather.temperature == format("en_GB").temperature(Double(index) / 10))
            #expect(weather.hours.points.first?.temperature == Double(index) / 10)
            // The 12th until midnight, then the 13th.
            #expect(weather.high == (index == 0 ? "12°" : "13°"))
            #expect(weather.days.first?.highText == (index == 0 ? "13°" : "14°"))
            #expect(weather.warning == nil)
        }
        #expect(weather(timeline, at: now.addingTimeInterval(12 * Self.hour)) == nil)
    }

    @Test func whatIsMeasuredAndWarnedOfIsNeverCarried() throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try made(at: now, from: try prague.at(6, 12, 23), in: prague)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        #expect(weather(timeline, at: now)?.temperature == "35°")
        #expect(weather(timeline, at: now)?.warning != nil)
        for entry in timeline.entries.dropFirst().dropLast() {
            let forecast = try #require(entry.forecast)
            #expect(forecast.current == nil && forecast.warnings == nil)
        }
    }

    /// Rain from 3:00 to 6:00.
    @Test func theSentenceIsThatOfTheHour() throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try made(at: now, from: try prague.at(6, 12, 23), in: prague, wet: [4, 5, 6])
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        func sentence(_ hour: Int) throws -> String? {
            weather(timeline, at: try prague.at(6, 13, hour, 30))?.sentences.first
        }
        #expect(try sentence(1) == "Dry until 03:00.")
        #expect(try sentence(3) == "Stops at 06:00.")
        #expect(try sentence(5) == "Stops at 06:00.")
        #expect(try sentence(6)?.hasPrefix("Dry") == true)
    }

    /// Hours that begin at half past, and a midnight in the middle of one.
    @Test func halfAnHourOff() throws {
        let zone = try TestZone("Asia/Kolkata")
        let now = try zone.at(6, 12, 23, 40)
        let forecast = try made(at: now, from: try zone.at(6, 12, 23, 30), in: zone)
        let timeline = WidgetTimeline(place: try place(zone), forecast: forecast, now: now, failures: 0)
        #expect(minutes(timeline, from: now) == [0, 5, 20, 50, 60] + (1...11).map { 50 + $0 * 60 } + [720])
        #expect(weather(timeline, at: try zone.at(6, 12, 23, 50))?.high == "12°")
        #expect(weather(timeline, at: try zone.at(6, 13, 0, 10))?.high == "13°")
        #expect(weather(timeline, at: try zone.at(6, 13, 0, 10))?.hours.points.first?.temperature == 0)
        #expect(weather(timeline, at: try zone.at(6, 13, 8, 40))?.hours.points.first?.temperature == 0.9)
    }

    /// Twelve hours are twelve hours, whatever the clock on the wall does. 7:10 is the 8th hour after 23:00, or the
    /// 7th or 9th.
    @Test(arguments: [(3, 28, 7), (10, 24, 9), (6, 12, 8)])
    func theNightsOnWhichTheClocksChange(month: Int, day: Int, hours: Int) throws {
        let now = try prague.at(month, day, 23, 24)
        let forecast = try made(at: now, from: try prague.at(month, day, 23), in: prague)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        #expect(minutes(timeline, from: now) == [0, 5, 36, 60] + (1...11).map { 36 + $0 * 60 } + [720])

        let morning = try #require(weather(timeline, at: try prague.at(month, day + 1, 7, 10)))
        #expect(morning.hours.points.first?.temperature == Double(hours) / 10)
        #expect(morning.hours.columns.map(\.label).prefix(3) == ["7", "9", "11"])
        #expect(morning.high == "\(day + 1)°")
    }

    // MARK: The end, the reload, and odd forecasts

    /// Every reload of the night fails. The kept forecast goes on where the last timeline was, and no longer.
    @Test(arguments: [61.0, 300, 719])
    func aTimelineMadeOfAnExpiredForecast(later: Double) throws {
        let made = try prague.at(6, 12, 23, 24)
        let now = made.addingTimeInterval(later * Self.minute)
        let forecast = try inPrague(at: made)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 2)
        #expect(timeline.entries.first?.madeAt == made)
        #expect(timeline.entries.first?.forecast != nil)
        #expect(timeline.entries.last?.date == made.addingTimeInterval(12 * Self.hour))
        #expect(timeline.entries.last?.forecast == nil && timeline.entries.last?.madeAt == nil)
        #expect(!WidgetTimeline.isAnswered(by: forecast, isNew: false, at: now))
        #expect(!WidgetTimeline.isAnswered(by: forecast, isNew: true, at: now))
    }

    @Test func afterTwelveHoursTheFrogSleeps() throws {
        let made = try prague.at(6, 12, 23, 24)
        let now = made.addingTimeInterval(12 * Self.hour)
        let timeline = WidgetTimeline(place: try place(prague), forecast: try inPrague(at: made), now: now, failures: 3)
        #expect(timeline.entries == [.init(date: now, forecast: nil, madeAt: nil)])
    }

    @Test(arguments: [5.0, 20, 60, 150], 0...4)
    func carryingDoesNotMoveTheReload(hoursLast: Double, failures: Int) throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try made(at: now, from: try prague.at(6, 12, 23), in: prague, hoursLast: hoursLast)
        for later in [0.0, 4, 100, 700] {
            for mayAsk in [true, false] {
                let reloads = try [0, WidgetTimeline.carry].map {
                    WidgetTimeline(
                        place: try place(prague), forecast: forecast, now: now.addingTimeInterval(later * Self.minute),
                        failures: failures, carry: $0, mayAskBeforeExpiry: mayAsk).reload
                }
                #expect(reloads[0] == reloads[1], "\(later)")
            }
        }
    }

    /// Whichever expires first, the time is told as soon as one of them is old.
    @Test(arguments: [(20.0, 45.0), (45, 20), (30, 30)])
    func theTimeIsToldFromTheFirstExpiryOn(hoursLast: Double, daysLast: Double) throws {
        let now = try prague.at(6, 12, 9)
        let forecast = try made(at: now, from: now, in: prague, hoursLast: hoursLast, daysLast: daysLast)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        #expect(Set([5, Int(hoursLast), Int(daysLast)]).isSubset(of: minutes(timeline, from: now)))
        for entry in timeline.entries.dropLast() {
            let isOld = entry.date >= now.addingTimeInterval(min(hoursLast, daysLast) * Self.minute)
            #expect((entry.madeAt == nil) == !isOld)
            #expect(entry.forecast?.hours != nil && entry.forecast?.days != nil)
        }
    }

    /// A service that lets its hours live for longer than we would carry them is left alone.
    @Test func aLongerLifeIsNotCutShort() throws {
        let now = try prague.at(6, 12, 9)
        let forecast = try made(at: now, from: now, in: prague, hoursLast: 900, daysLast: 900)
        #expect(forecast.carried(for: WidgetTimeline.carry, at: now) == forecast)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        #expect(minutes(timeline, from: now).last == 900)
        #expect(timeline.entries.allSatisfy { $0.madeAt == nil })
    }

    /// The clock was set back since. How old the forecast is cannot be said, so only its own expiry counts.
    @Test func aForecastFromTheFutureIsNotCarried() throws {
        let now = try prague.at(6, 12, 9)
        let forecast = try made(at: now.addingTimeInterval(600), from: now, in: prague)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0)
        #expect(minutes(timeline, from: now).last == 70)
        #expect(timeline.entries.allSatisfy { $0.madeAt == nil })
    }

    @Test func switchedOffNothingIsCarried() throws {
        let now = try prague.at(6, 12, 23, 24)
        let forecast = try inPrague(at: now)
        #expect(forecast.carried(for: 0, at: now) == forecast)
        let timeline = WidgetTimeline(place: try place(prague), forecast: forecast, now: now, failures: 0, carry: 0)
        #expect(minutes(timeline, from: now) == [0, 5, 36, 60])
        #expect(timeline.entries.allSatisfy { $0.madeAt == nil })
    }

    @Test func theOwnerSaidTwelveHours() {
        #expect(WidgetTimeline.carry == 12 * Self.hour)
    }

    // MARK: The words

    @Test func theTimeInBothLanguages() throws {
        let made = try prague.at(6, 12, 23, 24)
        func words(_ locale: String) -> MadeTime { MadeTime(made, timeZone: prague.timeZone, format: format(locale)) }
        #expect(words("en_GB").text == "Forecast from 23:24")
        #expect(words("cs_CZ").text == "Předpověď ze 23:24")
        #expect(words("cs_CZ").clock == "23:24" && words("cs_CZ").shortClock == "23:24")
        #expect(words("en_US").text == "Forecast from 11:24\u{202f}PM")
        #expect(words("en_US").clock == "11:24\u{202f}PM")
        #expect(words("en_US").shortClock == "11\u{202f}PM")
        #expect(words("ko_KR").shortClock == "오후 11시")
        #expect(words("hi_IN").shortClock == "रात 11")
    }

    /// Of every 12-hour clock there is: the hour that had begun, never the same as twelve hours later.
    @Test func theShortTimeSaysItsHalfOfTheDay() throws {
        let locales = (Locale.availableIdentifiers + ["cs_CZ@hours=h12", "en_KR"]).map { Locale(identifier: $0) }
            .filter { [.oneToTwelve, .zeroToEleven].contains($0.hourCycle) }
        #expect(locales.count > 100)
        for locale in locales {
            func short(_ hour: Int, _ minute: Int) throws -> String {
                MadeTime(
                    try prague.at(6, 12, hour, minute), timeZone: prague.timeZone, format: WeatherFormat(locale: locale)
                ).shortClock
            }
            for hour in 0..<12 {
                #expect(try short(hour, 24) != short(hour + 12, 24), "\(locale.identifier) \(hour)")
                #expect(try short(hour, 0) == short(hour, 59), "\(locale.identifier) \(hour)")
            }
        }
    }

    /// In the clock of the place, not of the device.
    @Test func theTimeIsThatOfThePlace() throws {
        let zone = try TestZone("Asia/Kolkata")
        let made = MadeTime(try zone.at(6, 12, 23, 24), timeZone: zone.timeZone, format: format("en_GB"))
        #expect(made.clock == "23:24")
        // There the hour begins at half past the hour of others.
        let american = MadeTime(try zone.at(6, 12, 23, 24), timeZone: zone.timeZone, format: format("en_US"))
        #expect(american.shortClock == "11\u{202f}PM")
    }

    /// Ze dvou, tří, čtyř, šesti, sedmi, dvanácti to čtrnácti, šestnácti, sedmnácti, dvaceti and on.
    @Test(arguments: 0..<24)
    func prepositionOfEveryHour(hour: Int) throws {
        let made = try prague.at(6, 12, hour, 5)
        let ze = [2, 3, 4, 6, 7, 12, 13, 14, 16, 17, 20, 21, 22, 23].contains(hour) ? "ze" : "z"
        let words = MadeTime(made, timeZone: prague.timeZone, format: format("cs_CZ"))
        #expect(words.text == "Předpověď \(ze) \(hour):05")
    }
}
