import Foundation
import Testing
@testable import WeatherFrogKit

struct WidgetHoursTests {
    private func hours(
        _ hours: [HourForecast], now: Date, zone: TestZone, count: Int = 5, locale: String = "en_GB"
    ) throws -> WidgetHours {
        let forecast = Forecast(
            place: try Places.prague(), fetchedAt: now, current: nil,
            hours: Expiring(hours, expires: .distantFuture), days: nil, warnings: nil)
        return WidgetHours(
            hours: hours, headline: try #require(forecast.headline(at: now)), now: now, timeZone: zone.timeZone,
            count: count, format: format(locale))
    }

    @Test func everySecondHourHasAColumn() throws {
        let zone = try TestZone("Europe/Prague")
        let strip = try hours(
            madeHours(from: try zone.at(6, 12, 8), count: 48), now: try zone.at(6, 12, 9, 41), zone: zone)
        #expect(strip.columns.map(\.label) == ["9", "11", "13", "15", "17"])
        #expect(strip.columns.map(\.isNow) == [true, false, false, false, false])
        #expect(strip.points.map(\.offset) == Array(0...8))
    }

    /// The hour between two columns is seen in the column before it, when it is the wetter one.
    @Test(arguments: [
        ([Int](), [String?](repeating: nil, count: 5)),
        ([3], [nil, "80%", nil, nil, nil]),
        ([2], [nil, "80%", nil, nil, nil]),
        ([1], ["80%", nil, nil, nil, nil]),
        ([9], [nil, nil, nil, nil, "80%"]),
        ([2, 3, 4], [nil, "80%", "80%", nil, nil]),
    ])
    func aWetHourBetweenTwoColumnsDoesNotVanish(wet: [Int], chances: [String?]) throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        let made = madeHours(from: start, count: 24) {
            wet.contains($0)
                ? madeHour($1, temperature: 5, symbol: "cloud.rain", chance: 0.8, amount: 1) : madeHour($1, temperature: 10)
        }
        let strip = try hours(made, now: start, zone: zone)
        #expect(strip.columns.map(\.chance) == chances)
        #expect(strip.columns.map { $0.symbolName == "cloud.rain" } == chances.map { $0 != nil })
        // The temperature stays that of its own hour.
        #expect(strip.columns.map(\.figure) == [0, 2, 4, 6, 8].map { wet.contains($0) ? "5°" : "10°" })
    }

    @Test func theWetterOfTwoWetHoursIsShown() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        func strip(_ own: Double, _ next: Double) throws -> String? {
            let made = madeHours(from: start, count: 9) {
                $0 == 2 ? madeHour($1, chance: 0.5, amount: own) : $0 == 3 ? madeHour($1, chance: 0.9, amount: next) : madeHour($1)
            }
            return try hours(made, now: start, zone: zone).columns[1].chance
        }
        #expect(try strip(1, 2) == "90%")
        #expect(try strip(2, 1) == "50%")
        #expect(try strip(1, 1) == "50%")
    }

    /// 0.04 mm is written as zero, so it gives no chance, no sign and no column.
    @Test(arguments: [(0.04, false), (0.06, true)])
    func rainThatIsWrittenAsZeroIsNotTold(amount: Double, isTold: Bool) throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        func strip(_ wet: Int, without missing: Int? = nil) throws -> WidgetHours {
            let made = madeHours(from: start, count: 24) {
                $0 == wet ? madeHour($1, symbol: "cloud.rain", chance: 0.8, amount: amount) : madeHour($1)
            }.enumerated().filter { $0.offset != missing }.map(\.element)
            return try hours(made, now: start, zone: zone)
        }
        #expect(try strip(2).isWet == isTold)
        #expect(try strip(3).isWet == isTold)
        #expect(try strip(3).columns.contains { $0.symbolName == "cloud.rain" } == isTold)
        #expect(try strip(5, without: 4).columns.contains { $0.offset == 4 } == isTold)
    }

    @Test func nowRepeatsTheBigNumber() throws {
        let zone = try TestZone("Europe/Prague")
        let now = try zone.at(6, 12, 9, 41)
        let made = madeHours(from: try zone.at(6, 12, 9), count: 24) { madeHour($1, symbol: "sun.max") }
        let strip = WidgetHours(
            hours: made, headline: try observed(.clear, temperature: 17, at: now), now: now, timeZone: zone.timeZone,
            count: 5, format: format("en_GB"))
        #expect(strip.columns[0].figure == "17°")
        #expect(strip.points[0].temperature == 17)
        // And the sky as it was observed.
        #expect(strip.columns.map(\.symbolName) == ["cloud", "sun.max", "sun.max", "sun.max", "sun.max"])
        #expect(strip.columns[1].figure == "10°")
    }

    @Test func aFigureIsRepeatedOnlyWhenItIsNewsOrDue() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        let same = try hours(madeHours(from: start, count: 24), now: start, zone: zone, count: 7)
        #expect(same.columns.map(\.showsFigure) == [true, false, false, true, false, false, true])
        #expect(same.columns.map(\.showsSymbol) == [true, false, false, false, false, false, false])

        let rising = madeHours(from: start, count: 24) { madeHour($1, temperature: Double($0)) }
        #expect(try hours(rising, now: start, zone: zone).columns.allSatisfy(\.showsFigure))
        // Long figures never stand side by side.
        let cold = madeHours(from: start, count: 24) { madeHour($1, temperature: Double($0) - 40) }
        #expect(try hours(cold, now: start, zone: zone).columns.map(\.showsFigure) == [true, false, true, false, true])
    }

    @Test func aMissingHourLeavesAGap() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        let made = madeHours(from: start, count: 24).enumerated().filter { $0.offset != 4 }.map(\.element)
        let strip = try hours(made, now: start, zone: zone)
        #expect(strip.columns.map(\.offset) == [0, 2, 6, 8])
        #expect(strip.points.map(\.offset) == [0, 1, 2, 3, 5, 6, 7, 8])
    }

    /// A wet hour is told in the column before it, even when that column has no hour of its own.
    @Test func aWetHourAfterAMissingOneDoesNotVanish() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        let made = madeHours(from: start, count: 24) {
            $0 == 5 ? madeHour($1, symbol: "cloud.rain", chance: 0.8, amount: 3) : madeHour($1)
        }.enumerated().filter { $0.offset != 4 }.map(\.element)
        let strip = try hours(made, now: start, zone: zone)
        #expect(strip.columns.map(\.offset) == [0, 2, 4, 6, 8])
        #expect(strip.columns.map(\.label) == ["9", "11", "13", "15", "17"])
        #expect(strip.columns.map(\.chance) == [nil, nil, "80%", nil, nil])
        #expect(strip.columns[2].symbolName == "cloud.rain")
        // Nothing is known of the temperature at 13:00.
        #expect(strip.columns[2].figure.isEmpty && !strip.columns[2].showsFigure)
        #expect(!strip.points.contains { $0.offset == 4 })
    }

    @Test func fewHoursGiveFewColumns() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        #expect(try hours(madeHours(from: start, count: 1), now: start, zone: zone).columns.count == 1)
        #expect(try hours(madeHours(from: start, count: 4), now: start, zone: zone).columns.count == 2)
    }

    /// The spring night has no 02:00, the autumn night has it twice.
    @Test(arguments: [(3, 29, ["0", "3", "5", "7", "9"]), (10, 25, ["0", "2", "3", "5", "7"])])
    func hoursAreCountedThroughAClockChange(month: Int, day: Int, labels: [String]) throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(month, day)
        #expect(try hours(madeHours(from: start, count: 24), now: start, zone: zone).columns.map(\.label) == labels)
    }

    @Test(arguments: [
        ("Asia/Kolkata", "en_GB", "9"), ("America/New_York", "en_US", "9\u{202f}AM"), ("Europe/Prague", "cs_CZ", "9"),
    ])
    func labelsFollowTheClockOfTheLanguage(zone identifier: String, locale: String, label: String) throws {
        let zone = try TestZone(identifier)
        let start = try zone.at(6, 12, 9)
        #expect(try hours(madeHours(from: start, count: 3), now: start, zone: zone, locale: locale).columns[0].label == label)
        #expect(HourLabel.text(start + 1800, locale: Locale(identifier: locale), timeZone: zone.timeZone) == "9:30")
    }

    @Test func fewerColumnsAreTheFirstOnes() throws {
        let zone = try TestZone("Europe/Prague")
        let start = try zone.at(6, 12, 9)
        let made = madeHours(from: start, count: 24) { madeHour($1, temperature: Double($0) - 14) }
        let seven = try hours(made, now: start, zone: zone, count: 7)
        #expect(seven.prefix(3) == (try hours(made, now: start, zone: zone, count: 3)))
        #expect(seven.prefix(7) == seven)
    }
}

struct WidgetWeatherTests {
    @Test func aDrawnMoodSaysWhatTheDrawingSays() throws {
        let zone = try TestZone("Europe/Prague")
        let moment = SampleMood.sun.moment
        let forecast = Forecast.sample(.sun, at: try Places.prague(), date: moment, timeZone: zone.timeZone)
        let weather = try #require(WidgetWeather(
            forecast: forecast, now: moment, timeZone: zone.timeZone, format: format("cs_CZ")))
        #expect(weather.temperature == "21°")
        #expect(weather.high == "27°" && weather.low == "13°")
        #expect(weather.sentences == ["Beze srážek do neděle.", "Nejtepleji v 16:00."])
        #expect(weather.days.map(\.name) == ["So", "Ne", "Po", "Út", "St"])
        #expect(weather.days.map(\.highText) == ["29°", "24°", "21°", "23°", "26°"])
        #expect(weather.warning == nil)
        // Sunday and Monday are wet. The other days have a chance too, but nothing falls.
        #expect(weather.days.map { $0.chance != nil } == [false, true, true, false, false])
        #expect(weather.spokenTemperature == format("cs_CZ").spokenTemperature(21))
        #expect(weather.spokenTemperature != weather.temperature)
    }

    @Test(arguments: SampleMood.allCases)
    func everyMoodHasSomethingToShowUntilItExpires(_ mood: SampleMood) throws {
        let zone = try TestZone("Europe/Prague")
        let forecast = Forecast.sample(mood, at: try Places.prague(), date: mood.moment, timeZone: zone.timeZone)
        func weather(_ date: Date) -> WidgetWeather? {
            WidgetWeather(forecast: forecast, now: date, timeZone: zone.timeZone, format: format("en_GB"))
        }
        // The same sky as on the page.
        #expect(weather(mood.moment)?.sky == forecast.skyWeather(
            at: mood.moment, timeZone: zone.timeZone, format: format("en_GB")))
        #expect(weather(mood.moment) != nil)
        #expect(weather(mood.moment + 3600) == nil)
    }

    @Test func aDayShowsNoRainThatIsWrittenAsZero() throws {
        let zone = try TestZone("Europe/Prague")
        let forecast = Forecast.sample(
            .faintDrizzle, at: try Places.prague(), date: SampleMood.faintDrizzle.moment, timeZone: zone.timeZone,
            lifetime: 24 * 3600)
        let weather = try #require(WidgetWeather(
            forecast: forecast, now: SampleMood.faintDrizzle.moment, timeZone: zone.timeZone, format: format("en_GB")))
        #expect(weather.days.prefix(3).map(\.chance) == [nil, "50%", "80%"])
        #expect(weather.days.prefix(3).map(\.symbolName) == ["cloud.sun", "cloud.drizzle", "cloud.rain"])
        #expect(weather.sentences.first == "Dry until Sunday.")
    }

    @Test func theGravestWarningIsShownAsItCame() {
        func warning(_ severity: OfficialWarning.Severity, _ text: String) -> OfficialWarning {
            OfficialWarning(agency: "A", summary: text, region: nil, severity: severity, detailsURL: URL(filePath: "/"))
        }
        let all = [warning(.unknown, "1"), warning(.minor, "2"), warning(.severe, "3"), warning(.severe, "4")]
        #expect(WarningReport(coverage: .available, warnings: all).gravest?.summary == "3")
        #expect(WarningReport(coverage: .available, warnings: []).gravest == nil)
    }
}

struct WidgetLineTests {
    private let two = ["Stops at 10:00, back at 17:00.", "Warmest at 16:00."]

    private func choice(_ family: WidgetLine.Family, _ sentences: [String], hasRange: Bool = true, room: Int) -> WidgetLine {
        WidgetLine.choice(for: family, sentences: sentences, hasRange: hasRange) { line in
            switch line {
            case .sentence(let text): text.count <= room
            case .nameWithRange: room >= 15
            case .name: false
            }
        }
    }

    @Test(arguments: WidgetLine.Family.allCases)
    func aSentenceIsSaidInFullOrNotAtAll(_ family: WidgetLine.Family) {
        #expect(choice(family, two, room: 99) == .sentence(family == .large ? two.joined(separator: " ") : two[0]))
        #expect(choice(family, two, room: 30) == .sentence(two[0]))
        #expect(choice(family, two, room: 29) == (family == .rectangular ? .nameWithRange : .name))
        #expect(choice(family, two, room: 5) == .name)
        #expect(choice(family, two, hasRange: false, room: 29) == .name)
        #expect(choice(family, [], room: 99) == (family == .rectangular ? .nameWithRange : .name))
    }

    @Test(arguments: [
        ("Stops at 10:00, back from 12:00 to 19:00.", "Stops at~10:00, back from~12:00 to~19:00."),
        ("Ustane v 10:00, znovu od 12:00 do 19:00.", "Ustane v~10:00, znovu od~12:00 do~19:00."),
        ("O půlnoci 27°.", "O~půlnoci 27°."), ("Dry until", "Dry until"), ("", ""),
    ])
    func shortWordsStayWithTheNextOne(text: String, expected: String) {
        #expect(text.keepingShortWords == expected.replacing("~", with: "\u{a0}"))
    }

    @Test func everyWordOfOneLetterStaysWithTheNextOneInCzech() {
        let text = "V rozsahu, v jakém je web s daty a texty k dispozici, i u nás."
        #expect(text.keepingShortCzechWords
            == "V~rozsahu, v~jakém je web s~daty a~texty k~dispozici, i~u~nás.".replacing("~", with: "\u{a0}"))
        #expect("What a day I had".keepingShortWords == "What a day I had")
    }
}

struct WidgetPlacesTests {
    /// A book that cannot be read is no reason to say that there is no place.
    @Test func anUnreadBookIsNotAnEmptyOne() throws {
        #expect(WidgetPlace(nil, in: nil) == .unread && WidgetPlace("town-3", in: nil) == .unread)
        #expect(WidgetPlace(nil, in: PlaceBook()) == .none)
        #expect(WidgetPlace("town-99", in: PlaceBook()) == .none)
        #expect(WidgetPlace("town-99", in: try book()) == .removed)
        #expect(WidgetPlace("town-3", in: try book()) == .found(try town(3)))
    }

    private func town(_ id: Int) throws -> Place {
        try #require(Place(town: Town(
            id: id, name: "Town \(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
            latitude: 50, longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1)))
    }

    private func book(here: Bool = true) throws -> PlaceBook {
        let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var book = PlaceBook()
        book.use(try town(3), at: now)
        book.pin(try town(2))
        book.pin(try town(1))
        if here { book.locate(Place(kind: .here(near: nil), coordinate: try Places.prague()), at: now) }
        return book
    }

    @Test func myLocationComesFirstThenPinnedThenRecent() throws {
        #expect(try book().widgetChoices.map(\.id) == ["here", "town-2", "town-1", "town-3"])
        #expect(try book(here: false).widgetChoices.map(\.id) == ["town-2", "town-1", "town-3"])
    }

    @Test func aDeletedPlaceIsNotReplacedByAnother() throws {
        var book = try book(here: false)
        #expect(book.widgetPlace(nil)?.id == "town-2")
        #expect(book.widgetPlace("town-3")?.id == "town-3")
        #expect(book.widgetPlace("here") == nil)
        book.remove(try town(3))
        #expect(book.widgetPlace("town-3") == nil)
        #expect(PlaceBook().widgetPlace(nil) == nil)
    }

    @Test(arguments: PlaceLink.Page.allCases)
    func aLinkSurvivesTheWayThroughAnAddress(_ page: PlaceLink.Page) throws {
        for place in try book().widgetChoices.map(\.id) + ["pin-\(UUID().uuidString)"] {
            let link = PlaceLink(place: place, page: page)
            #expect(PlaceLink(try #require(link.url)) == link)
        }
        #expect(PlaceLink(place: "town-1").url?.absoluteString == "weatherfrog://today/town-1")
    }

    @Test(arguments: [
        "https://today/town-1", "weatherfrog://today", "weatherfrog://today/", "weatherfrog://settings/town-1",
        "weatherfrog:today/town-1", "weatherfrog://today/town-1/more", "weatherfrog://today/town-1?x=1", "weatherfrog://",
        "weatherfrog://today/town-1/", "weatherfrog://today/town-1#x", "weatherfrog://me@today/town-1",
        "weatherfrog://today:80/town-1", "weatherfrog://today/town%2D1", "weatherfrog://today/town-1%2F..",
        "Weatherfrog://today/town-1", "weatherfrog://today//town-1",
    ])
    func anythingElseIsNoLink(_ text: String) throws {
        #expect(PlaceLink(try #require(URL(string: text))) == nil)
    }

    @Test func aLinkIsCheckedAgainstTheBook() throws {
        let book = try book()
        #expect(PlaceLink(place: "town-3", page: .warnings).place(in: book)?.id == "town-3")
        #expect(PlaceLink(place: "town-99").place(in: book) == nil)
    }
}
