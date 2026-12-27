import Foundation
import Testing
@testable import WeatherFrogKit

/// The sample towns of the app, as the town list has them.
private struct SampleTown: Sendable {
    let id: Int
    let name: String
    let zone: String
    let latitude: Double
    let longitude: Double

    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .gmt }
    var coordinate: Coordinate { Coordinate(latitude: latitude, longitude: longitude) ?? origin }
}

private let origin = Coordinate(latitude: 0, longitude: 0)!

private let towns: [String: SampleTown] = [
    "prague": SampleTown(id: 3067696, name: "Prague", zone: "Europe/Prague", latitude: 50.088, longitude: 14.4208),
    "brno": SampleTown(id: 3078610, name: "Brno", zone: "Europe/Prague", latitude: 49.1952, longitude: 16.608),
    "oslo": SampleTown(id: 3143244, name: "Oslo", zone: "Europe/Oslo", latitude: 59.9127, longitude: 10.7461),
    "longyearbyen": SampleTown(
        id: 2729907, name: "Longyearbyen", zone: "Arctic/Longyearbyen", latitude: 78.2233, longitude: 15.6469),
    "sydney": SampleTown(
        id: 2147714, name: "Sydney", zone: "Australia/Sydney", latitude: -33.8678, longitude: 151.2073),
    "reykjavik": SampleTown(
        id: 3413829, name: "Reykjavík", zone: "Atlantic/Reykjavik", latitude: 64.1355, longitude: -21.8954),
    "tokyo": SampleTown(id: 1850147, name: "Tokyo", zone: "Asia/Tokyo", latitude: 35.6895, longitude: 139.6917),
    "seville": SampleTown(id: 2510911, name: "Sevilla", zone: "Europe/Madrid", latitude: 37.3828, longitude: -5.9732),
    "springfieldMissouri": SampleTown(
        id: 4409896, name: "Springfield", zone: "America/Chicago", latitude: 37.2153, longitude: -93.2982),
    "springfieldMassachusetts": SampleTown(
        id: 4951788, name: "Springfield", zone: "America/New_York", latitude: 42.1015, longitude: -72.5898),
]

private struct Made {
    let forecast: Forecast
    let town: SampleTown
    let calendar: Calendar
    let hours: [HourForecast]
    let days: [DayForecast]
    let current: CurrentWeather
    let warnings: WarningReport

    init(_ mood: SampleMood, town key: String? = nil, date: Date? = nil) throws {
        town = try #require(towns[key ?? mood.townKey])
        calendar = LocalHours.calendar(town.timeZone)
        forecast = .sample(mood, at: town.coordinate, date: date ?? mood.moment, timeZone: town.timeZone)
        hours = try #require(forecast.hours?.value)
        days = try #require(forecast.days?.value)
        current = try #require(forecast.current?.value)
        warnings = try #require(forecast.warnings?.value)
    }

    func hours(of day: DayForecast) -> [HourForecast] {
        hours.filter { calendar.isDate($0.date, inSameDayAs: day.date) }
    }

    func clock(_ date: Date) -> [Int] {
        let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        return [parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0, parts.minute ?? 0]
    }

    /// An hour is light when the last sunrise or sunset before it was a sunrise. Days whose sunset
    /// comes before their sunrise, or which have only one of the two, are read the same way.
    ///
    /// - Parameter otherSunsets: a day holds one sunset, so a second one has to be told.
    func expectDaylightFollowsTheSun(otherSunsets: [Date] = []) {
        let listed = days
            .flatMap { [($0.sun.sunrise, true), ($0.sun.sunset, false)] }
            .compactMap { time, isRise in time.map { (time: $0, isRise: isRise) } }
        let events = (listed + otherSunsets.map { (time: $0, isRise: false) }).sorted { $0.time < $1.time }
        for day in days {
            for hour in hours(of: day) {
                let last = events.last { $0.time <= hour.date }
                // With no event at all the sun stays up or down.
                let expected = last?.isRise ?? events.first.map { !$0.isRise } ?? (day.sun.noon != nil)
                #expect(hour.isDaylight == expected, "\(clock(hour.date))")
            }
        }
    }
}

struct SampleMoodTests {
    @Test(arguments: SampleMood.allCases)
    func hoursAreInOrderWithoutDoubles(mood: SampleMood) throws {
        let made = try Made(mood)
        #expect(made.hours.count == (mood == .missingHours ? 236 : 240))
        #expect(made.days.count == (mood == .missingHours ? 6 : 10))
        #expect(made.hours.first?.date == made.calendar.dateInterval(of: .hour, for: mood.moment)?.start)
        for (earlier, later) in zip(made.hours, made.hours.dropFirst()) where mood != .missingHours {
            #expect(later.date.timeIntervalSince(earlier.date) == 3600)
        }
        #expect(made.hours.map(\.date) == LocalHours.ordered(made.hours).map(\.date))
        #expect(made.days.first?.date == made.calendar.startOfDay(for: mood.moment))
        #expect(made.forecast.isComplete(at: mood.moment))
    }

    @Test(arguments: SampleMood.allCases)
    func daylightFollowsSunriseAndSunset(mood: SampleMood) throws {
        let made = try Made(mood)
        made.expectDaylightFollowsTheSun()
        for hour in made.hours {
            #expect(!hour.symbolName.hasSuffix(".fill"))
            if ["sun.max", "cloud.sun"].contains(hour.symbolName) { #expect(hour.isDaylight) }
            if ["moon.stars", "cloud.moon"].contains(hour.symbolName) { #expect(!hour.isDaylight) }
        }
    }

    /// Without a warm and a cold end no line or colour of a day can be judged.
    @Test(arguments: SampleMood.allCases)
    func everyDayWarmsUpAndCoolsDown(mood: SampleMood) throws {
        let made = try Made(mood)
        for day in made.days.dropFirst() {
            let hours = made.hours(of: day)
            #expect(day.high - day.low >= 3)
            #expect(Set(hours.map(\.temperature)).count >= 3)
        }
        #expect(Set(made.days.map(\.high)).count >= 3)
    }

    /// Exactly, in whole degrees: the drawing's wobble of 0.4 degrees is rounded away.
    @Test(arguments: SampleMood.allCases)
    func everyHourLiesBetweenItsDaysLowAndHigh(mood: SampleMood) throws {
        let made = try Made(mood)
        for day in made.days {
            for hour in made.hours(of: day) {
                #expect(day.low <= hour.temperature && hour.temperature <= day.high, "\(made.clock(hour.date))")
                #expect(hour.temperature == hour.temperature.rounded())
            }
        }
    }

    /// Today's total is that of the hours from the running one on, as the drawing has it.
    @Test(arguments: SampleMood.allCases)
    func dayTotalsAreTheSumsOfTheHours(mood: SampleMood) throws {
        let made = try Made(mood)
        for day in made.days {
            let hours = made.hours(of: day)
            #expect(abs(day.precipitationAmount - hours.reduce(0) { $0 + $1.precipitationAmount }) < 0.05)
            #expect(abs(day.snowfall - hours.reduce(0) { $0 + $1.snowfall }) < 0.5)
            #expect((day.precipitation == .none) == (day.precipitationAmount == 0))
        }
    }

    /// Cairo's 24 April begins at 01:00, the days after it at midnight.
    @Test func daysAfterOneWithoutMidnight() throws {
        let zone = try TestZone("Africa/Cairo")
        let cairo = try #require(Coordinate(latitude: 30.0444, longitude: 31.2357))
        let forecast = Forecast.sample(.rain, at: cairo, date: try zone.at(4, 24, 13), timeZone: zone.timeZone)
        let days = try #require(forecast.days?.value)
        let hours = try #require(forecast.hours?.value)
        #expect(days.map(\.date) == [try zone.at(4, 24, 1)] + (try (25...33).map { try zone.at(4, $0) }))
        let calendar = LocalHours.calendar(zone.timeZone)
        for day in days {
            let sum = hours.filter { calendar.isDate($0.date, inSameDayAs: day.date) }
                .reduce(0) { $0 + $1.precipitationAmount }
            #expect(abs(day.precipitationAmount - sum) < 0.05, "\(day.date)")
        }
    }

    @Test(arguments: SampleMood.allCases)
    func onlyTwoMoodsWarn(mood: SampleMood) throws {
        let report = try Made(mood).warnings
        #expect(report.warnings.count == (mood == .severe ? 3 : mood == .frost ? 1 : 0))
        #expect(report.coverage == (report.warnings.isEmpty ? .unsupported : .available))
        for warning in report.warnings {
            #expect(warning.agency.hasPrefix("Sample "))
            #expect(warning.summary.hasPrefix("Sample warning: "))
            #expect(warning.detailsURL.host() == "example.com")
        }
    }

    @Test func theSevereWarningsDifferAsTheyShould() throws {
        let made = try Made(.severe)
        let warnings = made.warnings.warnings
        #expect(Set(warnings.map(\.severity)).count == 3)
        #expect(Set(warnings.map(\.agency)).count == 2)
        #expect(warnings.contains { (150...170).contains($0.summary.count) })
        #expect(warnings.filter { $0.region == nil }.count == 1)
        #expect(made.current.condition == .thunderstorm)
        #expect(made.current.temperature == 24)
        #expect(made.current.wind.gust == 28)
        #expect(made.hours.map(\.precipitationAmount).max() == 14)
        let frost = try Made(.frost).warnings.warnings
        #expect(frost.first?.severity == .moderate)
    }

    @Test(arguments: [
        (SampleMood.sun, [6, 12, 9, 41]), (.clearNight, [6, 12, 22, 41]), (.rain, [10, 16, 9, 41]),
        (.frost, [12, 25, 9, 41]), (.heat, [7, 24, 15, 41]), (.cloud, [11, 3, 13, 41]),
        (.fog, [11, 10, 9, 41]), (.frostDay, [1, 15, 12, 0]), (.severe, [8, 18, 16, 41]),
        (.midnightSun, [6, 21, 23, 41]), (.dryWeek, [4, 14, 10, 41]), (.missingHours, [6, 12, 9, 41]),
        (.faintDrizzle, [11, 20, 9, 41]),
    ])
    func momentsAreInTheTownsOwnTime(mood: SampleMood, expected: [Int]) throws {
        #expect(try Made(mood).clock(mood.moment) == expected)
    }

    @Test func theMoodsHaveWhatTheirNamesSay() throws {
        let cloud = try Made(.cloud)
        #expect(cloud.hours.allSatisfy { $0.condition == .cloudy })
        #expect(cloud.current.temperature == 12)
        #expect(cloud.days.allSatisfy { $0.precipitationAmount == 0 })

        let fog = try Made(.fog)
        for hour in fog.hours {
            let isFoggy = fog.clock(hour.date)[2] < 18
            #expect((hour.condition == .fog) == isFoggy)
            #expect((hour.visibility == 200) == isFoggy)
        }
        #expect(fog.current.temperature == 4)
        #expect(fog.current.visibility == 200)

        let frostDay = try Made(.frostDay)
        #expect(frostDay.current.temperature == -6)
        #expect(frostDay.current.condition == .clear)
        #expect(frostDay.current.isDaylight)

        let night = try Made(.clearNight)
        #expect(!night.current.isDaylight)
        #expect(night.current.symbolName == "moon.stars")

        let midnight = try Made(.midnightSun)
        #expect(midnight.current.isDaylight)
        #expect(midnight.hours.allSatisfy { $0.isDaylight && $0.condition == .clear })
        #expect(midnight.current.temperature == 7)
        #expect(midnight.days.allSatisfy { $0.sun.sunset == nil && $0.sun.sunrise == nil && $0.sun.noon != nil })

        let dry = try Made(.dryWeek)
        #expect(dry.hours.allSatisfy { $0.precipitationAmount == 0 && $0.precipitationChance == 0 })
        let fair: [WeatherCondition] = [.clear, .mostlyClear, .partlyCloudy]
        #expect(dry.days.allSatisfy { $0.precipitationAmount == 0 && fair.contains($0.condition) })
    }

    @Test func theFaintDrizzleIsHardlyThere() throws {
        let made = try Made(.faintDrizzle)
        #expect(made.current.temperature == 5 && made.hours[0].temperature == 3)
        #expect(made.current.condition == .partlyCloudy && made.hours[0].condition == .cloudy)
        #expect(made.days.prefix(4).map(\.precipitationAmount) == [0.01, 0, 0.2, 7.2])
        #expect(made.days.prefix(4).map(\.condition) == [.drizzle, .partlyCloudy, .drizzle, .rain])
        let outlook = Outlook(
            hours: made.hours, days: made.days, headline: made.forecast.headline(at: SampleMood.faintDrizzle.moment),
            now: SampleMood.faintDrizzle.moment, timeZone: made.calendar.timeZone)
        #expect(outlook?.sentences(format("en_GB")).first == "Dry until Sunday.")
    }

    @Test func missingHoursAreFourAtTheMiddleOfToday() throws {
        let missing = try Made(.missingHours)
        let whole = try Made(.sun)
        let gone = Set(whole.hours.map(\.date)).subtracting(missing.hours.map(\.date)).sorted()
        #expect(gone.map { missing.clock($0) } == [12, 13, 14, 15].map { [6, 12, $0, 0] })
        #expect(missing.days == Array(whole.days.prefix(6)))
    }

    @Test func farNorthInDecemberTheSunStaysDown() throws {
        let made = try Made(.frost)
        #expect(made.hours.allSatisfy { !$0.isDaylight })
        for day in made.days {
            #expect(day.sun.sunrise == nil)
            #expect(day.sun.noon == nil)
            #expect(day.sun.sunset == nil)
        }
    }

    @Test func sunTimesComeToTheMinute() throws {
        let made = try Made(.sun)
        let sun = try #require(made.days.first?.sun)
        let sunrise = try #require(sun.sunrise)
        let dawn = try #require(sun.dawn)
        let noon = try #require(sun.noon)
        let sunset = try #require(sun.sunset)
        let dusk = try #require(sun.dusk)
        #expect(dawn < sunrise && sunrise < noon && noon < sunset && sunset < dusk)
        // Prague, 12 June: about 4:53, 13:02 and 21:12.
        #expect(made.clock(sunrise)[2] == 4)
        #expect([12, 13].contains(made.clock(noon)[2]))
        #expect(made.clock(sunset)[2] == 21)
        for (time, level) in [(dawn, -6.0), (sunrise, SunHeight.horizon)] {
            #expect(SunHeight.degrees(at: time, place: made.town.coordinate) >= level)
            #expect(SunHeight.degrees(at: time - 60, place: made.town.coordinate) < level)
        }
    }

    /// The list of moods looks at each place at one common time, not at the mood's own moment.
    @Test(arguments: [
        (SampleMood.sun, "prague"), (.heat, "seville"), (.rain, "oslo"), (.frostDay, "longyearbyen"),
        (.clearNight, "sydney"), (.cloud, "brno"), (.fog, "reykjavik"), (.severe, "tokyo"),
    ])
    func theListOfMoodsHoldsTogether(mood: SampleMood, town: String) throws {
        let date = try Date("2026-06-12T13:41:00Z", strategy: .iso8601)
        let made = try Made(mood, town: town, date: date)
        #expect(made.hours.count == 240)
        #expect(made.days.count == 10)
        if mood == .fog { #expect(made.current.condition == .fog) }
        for (earlier, later) in zip(made.hours, made.hours.dropFirst()) {
            #expect(later.date.timeIntervalSince(earlier.date) == 3600)
        }
        for day in made.days {
            let hours = made.hours(of: day)
            #expect(hours.allSatisfy { day.low <= $0.temperature && $0.temperature <= day.high })
            #expect(abs(day.precipitationAmount - hours.reduce(0) { $0 + $1.precipitationAmount }) < 0.05)
        }
        made.expectDaylightFollowsTheSun()
    }

    /// The weeks in which the far north passes into and out of its long day and long night.
    /// 25 August sets twice, at 0:29 and again at 23:56.
    @Test(arguments: [
        ("2026-02-12", []), ("2026-04-15", []), ("2026-08-20", ["2026-08-25T21:56:00Z"]), ("2026-10-22", []),
    ])
    func daylightHoldsWhereTheSunStopsRisingOrSetting(day: String, otherSunsets: [String]) throws {
        let date = try Date("\(day)T12:00:00Z", strategy: .iso8601)
        let sunsets = try otherSunsets.map { try Date($0, strategy: .iso8601) }
        try Made(.sun, town: "longyearbyen", date: date).expectDaylightFollowsTheSun(otherSunsets: sunsets)
    }

    /// Reykjavik in June sets just after midnight, sometimes in the very first minute of a day.
    @Test func everySunTimeLiesInItsOwnDay() throws {
        let date = try Date("2026-06-12T13:41:00Z", strategy: .iso8601)
        let made = try Made(.fog, date: date)
        // The one in that first minute is not lost either.
        #expect(made.days.contains { $0.sun.sunset.map(made.clock) == [6, 16, 0, 0] })
        for day in made.days {
            let end = try #require(made.calendar.date(byAdding: .day, value: 1, to: day.date))
            let sun = day.sun
            for time in [sun.dawn, sun.sunrise, sun.noon, sun.sunset, sun.dusk].compactMap(\.self) {
                #expect(day.date <= time && time < end, "\(made.clock(day.date)): \(made.clock(time))")
            }
        }
    }

    @Test(arguments: SampleMood.allCases)
    func daySymbolsShowNoSunWhereItStaysDown(mood: SampleMood) throws {
        let made = try Made(mood)
        for day in made.days {
            let wrong = day.sun.noon == nil ? ["sun.max", "cloud.sun"] : ["moon.stars", "cloud.moon"]
            #expect(!wrong.contains(day.symbolName), "\(made.clock(day.date))")
            if day.condition == .clear {
                #expect(day.symbolName == (day.sun.noon == nil ? "moon.stars" : "sun.max"))
            }
        }
    }

    @Test(arguments: SampleMood.allCases)
    func aDaysWindIsTheStrongestOfItsHours(mood: SampleMood) throws {
        let made = try Made(mood)
        // The totals of the missing hours are those of the whole day.
        let whole = mood == .missingHours ? try Made(.sun) : made
        for day in made.days {
            let hours = whole.hours(of: day)
            #expect(day.wind.speed == hours.map(\.wind.speed).max(), "\(made.clock(day.date))")
            #expect(day.wind.gust == hours.compactMap(\.wind.gust).max(), "\(made.clock(day.date))")
        }
    }

    @Test func aClearDayOfThePolarNightCarriesTheMoon() throws {
        #expect(try Made(.frost).days.contains { $0.condition == .clear && $0.symbolName == "moon.stars" })
    }

    // MARK: The drawing

    /// The first 24 hours as `kit.js` of the drawing gives them, run once in node and copied here.
    private struct Drawing: Sendable {
        let mood: SampleMood
        let temperatures: [Double]
        let amounts: [Double]
        let conditions: String
        /// High, low and total of the first three days.
        let days: [[Double]]
    }

    private static let drawings = [
        Drawing(
            mood: .sun,
            temperatures: [
                21, 21, 22, 23, 24, 25, 26, 27, 26, 25, 23, 22,
                20, 18, 16, 17, 16, 15, 15, 16, 16, 17, 18, 21,
            ],
            amounts: Array(repeating: 0, count: 24),
            conditions: "mccmccccmccccmccccmccccm",
            days: [[27, 13, 0], [29, 15, 0], [24, 16, 7.5]]),
        Drawing(
            mood: .heat,
            temperatures: [
                39, 39, 39, 38, 37, 35, 32, 29, 28, 27, 25, 24,
                24, 24, 25, 27, 29, 30, 32, 35, 37, 38, 40, 41,
            ],
            amounts: Array(repeating: 0, count: 24),
            conditions: "cccmccccmccccmccccmccccm",
            days: [[40, 23, 0], [41, 24, 0], [39, 23, 0]]),
        Drawing(
            mood: .clearNight,
            temperatures: [
                16, 16, 16, 16, 16, 16, 15, 16, 17, 19, 20, 22,
                24, 25, 27, 28, 29, 29, 28, 28, 27, 25, 24, 22,
            ],
            amounts: Array(repeating: 0, count: 24),
            conditions: "cccmccccmccccmccccmccccm",
            days: [[27, 13, 0], [29, 15, 0], [24, 16, 7.5]]),
        Drawing(
            mood: .rain,
            temperatures: [9, 9, 9, 9, 10, 11, 10, 11, 11, 10, 9, 9, 9, 8, 7, 6, 6, 5, 5, 5, 6, 5, 6, 7],
            amounts: [1.4, 0, 0, 0.6, 1.1, 1.6, 1.7, 1.6, 1.3, 0.8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.5, 1],
            conditions: "roodrrrrrdoooooooooooodr",
            days: [[11, 6, 10.1], [10, 5, 7.9], [12, 7, 0]]),
        Drawing(
            mood: .frost,
            temperatures: [
                -14, -14, -14, -13, -12, -12, -12, -11, -11, -12, -13, -13,
                -14, -15, -16, -13, -13, -14, -14, -14, -13, -14, -13, -12,
            ],
            amounts: [1.4, 0, 0, 0, 0, 0, 0, 0, 0.6, 1.2, 1.5, 1.6, 1.5, 1.2, 0.6, 1, 0.8, 0.4, 0, 0, 0, 0, 0, 0],
            conditions: "sooooooosssssssssspppppp",
            days: [[-11, -17, 9.6], [-9, -14, 7.7], [-12, -19, 0]]),
    ]

    private static let letters: [Character: WeatherCondition] = [
        "c": .clear, "m": .mostlyClear, "p": .partlyCloudy, "o": .cloudy, "d": .drizzle, "r": .rain, "s": .snow,
    ]

    @Test(arguments: 0..<5)
    func theDrawnMoodsRepeatTheDrawing(index: Int) throws {
        let drawing = Self.drawings[index]
        let made = try Made(drawing.mood)
        let first = made.hours.prefix(24)
        #expect(first.map(\.temperature) == drawing.temperatures)
        #expect(first.map(\.precipitationAmount) == drawing.amounts)
        #expect(first.map(\.condition) == drawing.conditions.compactMap { Self.letters[$0] })
        for (day, expected) in zip(made.days, drawing.days) {
            #expect(day.high == expected[0])
            #expect(day.low == expected[1])
            #expect(abs(day.precipitationAmount - expected[2]) < 0.05)
        }
    }

    // MARK: Places

    @Test(arguments: towns.keys.sorted())
    func theTownsAreInTheTownList(key: String) async throws {
        let town = try #require(towns[key])
        let found = try await TownList().towns(matching: town.name, limit: 50)
        let listed = try #require(found.first { $0.id == town.id })
        #expect(listed.name == town.name)
        #expect(listed.timeZoneIdentifier == town.zone)
        #expect(listed.coordinate == town.coordinate)
    }

    @Test func everyMoodsTownIsKnown() {
        for mood in SampleMood.allCases {
            #expect(towns[mood.townKey] != nil)
        }
    }

    @Test(arguments: towns.keys.sorted())
    func aPlaceGetsItsOwnMood(key: String) async throws {
        let town = try #require(towns[key])
        let date = SampleMood.severe.moment
        let spots = [town.coordinate: SampleSpot(mood: .severe, timeZone: town.timeZone)]
        let source = SampleWeatherSource(moods: spots, now: { date })
        // Another point within the same hundredths of a degree, as the store would take it.
        let near = try #require(Coordinate(
            latitude: town.coordinate.latitude + 0.004, longitude: town.coordinate.longitude - 0.004))
        let own = try await source.forecast(at: near)
        #expect(own == .sample(.severe, at: near, date: date, timeZone: town.timeZone))

        let other = try #require(Coordinate(latitude: town.coordinate.latitude + 0.02, longitude: town.longitude))
        let usual = try await source.forecast(at: other)
        #expect(usual == .sample(at: other, date: date))
    }

    @Test func oneMoodCanCoverEveryOtherPlace() async throws {
        let prague = try #require(towns["prague"])
        let oslo = try #require(towns["oslo"])
        let date = SampleMood.fog.moment
        let source = SampleWeatherSource(
            moods: [prague.coordinate: SampleSpot(mood: .heat, timeZone: prague.timeZone)], everywhere: .fog,
            now: { date })
        #expect(try await source.forecast(at: prague.coordinate).current?.value.temperature == 39)
        let elsewhere = try await source.forecast(at: oslo.coordinate)
        let oneHourEast = try #require(TimeZone(secondsFromGMT: 3600))
        #expect(elsewhere == .sample(.fog, at: oslo.coordinate, date: date, timeZone: oneHourEast))
    }
}
