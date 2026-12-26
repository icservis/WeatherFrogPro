import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct OutlookTextTests {
    private let zone: TestZone

    init() throws {
        zone = try TestZone("Europe/Prague")
    }

    /// The outlook's rain sentence alone, with the temperature sentence checked and cut off.
    private func sentence(_ locale: String, from start: Date, count: Int, wet: Set<Int>) throws -> String {
        let result = try #require(Outlook(
            hours: rainyHours(from: start, count: count, wet: wet), days: [], headline: nil, now: start,
            timeZone: zone.timeZone))
        let text = result.text(format(locale))
        guard let temperature = result.temperature else { return text }
        let tail: String = switch temperature {
        case .midnight: locale.hasPrefix("cs") ? " O půlnoci 10°." : " 10° by midnight."
        case .tomorrow: locale.hasPrefix("cs") ? " Zítra až 10°." : " Up to 10° tomorrow."
        case .warmest: ""
        }
        #expect(text.hasSuffix(tail))
        return String(text.dropLast(tail.count))
    }

    @Test(arguments: [
        ([0], "Stops at 10:00.", "Ustane v 10:00."),
        ([0, 3], "Stops at 10:00, back from 12:00 to 13:00.", "Ustane v 10:00, znovu od 12:00 do 13:00."),
        ([0, 14, 15], "Stops at 10:00, back at 23:00.", "Ustane v 10:00, znovu ve 23:00."),
        ([3], "Dry until 12:00.", "Beze srážek do 12:00."),
        ([21], "Dry until tomorrow.", "Beze srážek do zítřka."),
    ])
    func sentences(wet: [Int], english: String, czech: String) throws {
        let start = try zone.at(6, 10, 9)
        #expect(try sentence("en_GB", from: start, count: 24, wet: Set(wet)) == english)
        #expect(try sentence("cs_CZ", from: start, count: 24, wet: Set(wet)) == czech)
    }

    @Test(arguments: [
        (30, "It stays wet.", "Srážky potrvají."),
        (25, "Stops tomorrow at 10:00.", "Ustane zítra v 10:00."),
        (29, "Stops tomorrow at 14:00.", "Ustane zítra ve 14:00."),
    ])
    func longRain(wetHours: Int, english: String, czech: String) throws {
        let start = try zone.at(6, 10, 9)
        // Thirty hours of rain are all there is to know in the first case.
        let count = wetHours == 30 ? 30 : max(wetHours + 3, 30)
        #expect(try sentence("en_GB", from: start, count: count, wet: Set(0..<wetHours)) == english)
        #expect(try sentence("cs_CZ", from: start, count: count, wet: Set(0..<wetHours)) == czech)
    }

    @Test(arguments: 0..<24)
    func prepositionOfEveryHour(hour: Int) throws {
        // Wet from the hour before, so that the rain stops at `hour` of 11 June.
        let start = try zone.at(6, 11, hour - 1)
        let time = String(format: "%02d:00", hour)
        let ve = [2, 3, 4, 12, 13, 14, 20, 21, 22, 23].contains(hour) ? "ve" : "v"
        let czech = try sentence("cs_CZ", from: start, count: 40, wet: [0])
        #expect(czech == "Ustane \(ve) \(hour):00.")
        #expect(try sentence("en_GB", from: start, count: 40, wet: [0]) == "Stops at \(time).")
    }

    @Test(arguments: [
        (3, "Ustane v 10:00, znovu ve 12:00."),
        (13, "Ustane v 10:00, znovu ve 22:00."),
    ])
    func prepositionOfTheReturn(back: Int, czech: String) throws {
        let start = try zone.at(6, 10, 9)
        #expect(try sentence("cs_CZ", from: start, count: back + 1, wet: [0, back]) == czech)
    }

    @Test func prepositionsWhenBothOrTheFirstTimeNeedIt() throws {
        let start = try zone.at(6, 10, 11)
        #expect(try sentence("cs_CZ", from: start, count: 4, wet: [0, 3]) == "Ustane ve 12:00, znovu ve 14:00.")
        #expect(try sentence("cs_CZ", from: start, count: 5, wet: [0, 4]) == "Ustane ve 12:00, znovu v 15:00.")
        #expect(try sentence("cs_CZ", from: start, count: 24, wet: [0, 3]) ==
            "Ustane ve 12:00, znovu od 14:00 do 15:00.")
    }

    @Test(arguments: [
        (10, "Friday", "v pátek", "pátku"), (11, "Saturday", "v sobotu", "soboty"),
        (12, "Sunday", "v neděli", "neděle"), (13, "Monday", "v pondělí", "pondělí"),
        (14, "Tuesday", "v úterý", "úterý"), (15, "Wednesday", "ve středu", "středy"),
        (16, "Thursday", "ve čtvrtek", "čtvrtka"),
    ])
    func everyWeekday(today: Int, english: String, on: String, until: String) throws {
        let start = try zone.at(6, today, 9)
        #expect(try sentence("en_GB", from: start, count: 60, wet: [48]) == "Dry until \(english).")
        #expect(try sentence("cs_CZ", from: start, count: 60, wet: [48]) == "Beze srážek do \(until).")
        #expect(try sentence("en_GB", from: start, count: 60, wet: Set(0..<48)) == "Stops on \(english).")
        #expect(try sentence("cs_CZ", from: start, count: 60, wet: Set(0..<48)) == "Ustane \(on).")
    }

    @Test(arguments: [
        (1, "Dry for the next day.", "Příští den beze srážek."),
        (2, "Dry for the next 2 days.", "Příští 2 dny beze srážek."),
        (4, "Dry for the next 4 days.", "Příští 4 dny beze srážek."),
        (5, "Dry for the next 5 days.", "Příštích 5 dní beze srážek."),
        (7, "Dry for the next 7 days.", "Příštích 7 dní beze srážek."),
    ])
    func plurals(days: Int, english: String, czech: String) throws {
        let start = try zone.at(6, 10, 9)
        #expect(try sentence("en_GB", from: start, count: 15 + days * 24, wet: []) == english)
        #expect(try sentence("cs_CZ", from: start, count: 15 + days * 24, wet: []) == czech)
    }

    @Test func twelveHourClock() throws {
        let start = try zone.at(6, 10, 9)
        // A narrow no-break space stands before "PM".
        #expect(try sentence("en_US", from: start, count: 14, wet: [7]) == "Dry until 4\u{202F}PM.")
    }

    /// By the hour shown, so 15:00 takes "ve" as 3 does, and 13:00 does not.
    @Test(arguments: 0..<24)
    func prepositionOfEveryHourOnATwelveHourClock(hour: Int) throws {
        let start = try zone.at(6, 11, hour - 1)
        let shown = hour % 12 == 0 ? 12 : hour % 12
        let ve = [2, 3, 4, 12].contains(shown) ? "ve" : "v"
        let text = try sentence("cs_CZ@hours=h12", from: start, count: 40, wet: [0])
        #expect(text.hasPrefix("Ustane \(ve) \(shown)"))
        // The full stop of "odp." is not doubled.
        #expect(text.hasSuffix(".") && !text.hasSuffix(".."))
    }

    @Test func halfHourZonesKeepTheirMinutes() throws {
        let india = try TestZone("Asia/Kolkata")
        let time = ClockTime(try india.at(6, 10, 16, 30), locale: Locale(identifier: "en_US"), timeZone: india.timeZone)
        #expect(time.text == "4:30\u{202F}PM")
    }

    /// India is half an hour off, so its hours start at half past.
    @Test(arguments: [("en_GB", "Dry until 14:30."), ("cs_CZ", "Beze srážek do 14:30.")])
    func halfHourZonesOnATwentyFourHourClock(locale: String, expected: String) throws {
        let india = try TestZone("Asia/Kolkata")
        let start = try india.at(6, 10, 9, 30)
        let result = try #require(Outlook(
            hours: rainyHours(from: start, count: 14, wet: [5]), days: [], headline: nil, now: start,
            timeZone: india.timeZone))
        #expect(result.text(format(locale)).hasPrefix(expected))
    }

    @Test func temperatureSentences() throws {
        let start = try zone.at(6, 10, 9)
        func text(_ locale: String, now: Date, temperature: (Int) -> Double) throws -> String {
            try #require(Outlook(
                hours: Array(rainyHours(from: start, count: 39, temperature: temperature)), days: [],
                headline: nil, now: now, timeZone: zone.timeZone)).text(format(locale))
        }
        let warm: (Int) -> Double = { $0 == 7 ? 20 : 8 }
        #expect(try text("en_GB", now: start, temperature: warm) == "Dry for the next day. Warmest at 16:00.")
        #expect(try text("cs_CZ", now: start, temperature: warm).hasSuffix("Nejtepleji v 16:00."))
        let early: (Int) -> Double = { $0 == 5 ? 20 : 8 }
        #expect(try text("cs_CZ", now: start, temperature: early).hasSuffix("Nejtepleji ve 14:00."))
        #expect(try text("cs_CZ", now: start) { _ in 8 }.hasSuffix("O půlnoci 8°."))
        let tomorrow: (Int) -> Double = { $0 == 20 ? 24 : 8 }
        let evening = try zone.at(6, 10, 18)
        #expect(try text("en_GB", now: evening, temperature: tomorrow).hasSuffix("Up to 24° tomorrow."))
        #expect(try text("cs_CZ", now: evening, temperature: tomorrow).hasSuffix("Zítra až 24°."))
        #expect(try text("en_US", now: evening, temperature: tomorrow).hasSuffix("Up to 75° tomorrow."))
    }

    @Test func showers() throws {
        let start = try zone.at(6, 10, 9)
        let result = try #require(Outlook(
            hours: rainyHours(from: start, count: 3, wet: [0]), days: [],
            headline: try observed(.clear, at: start), now: start, timeZone: zone.timeZone))
        #expect(result.text(format("en_GB")) == "Showers possible until 10:00.")
        #expect(result.text(format("cs_CZ")) == "Do 10:00 možné přeháňky.")
    }

    @Test(arguments: [WeatherCondition.snow, .sleet])
    func snowInPlaceOfShowers(condition: WeatherCondition) throws {
        let start = try zone.at(6, 10, 9)
        let hours = madeHours(from: start, count: 3) {
            $0 == 0 ? madeHour($1, condition: condition, chance: 0.8, amount: 1) : madeHour($1)
        }
        let result = try #require(Outlook(
            hours: hours, days: [], headline: try observed(.cloudy, at: start), now: start,
            timeZone: zone.timeZone))
        #expect(result.text(format("en_GB")) == "Snow possible until 10:00.")
        #expect(result.text(format("cs_CZ")) == "Do 10:00 možné sněžení.")
    }

    /// Apart, so that a narrow screen can give each its own line.
    @Test func theSentencesComeApart() throws {
        let start = try zone.at(6, 10, 9)
        let result = try #require(Outlook(
            hours: rainyHours(from: start, count: 24, wet: [0]), days: [], headline: nil, now: start,
            timeZone: zone.timeZone))
        #expect(result.sentences(format("en_GB")) == ["Stops at 10:00.", "10° by midnight."])
        #expect(result.sentences(format("cs_CZ")) == ["Ustane v 10:00.", "O půlnoci 10°."])
        #expect(result.text(format("en_GB")) == "Stops at 10:00. 10° by midnight.")
    }

    /// The coming night, said before 06:00.
    @Test func tomorrowBeforeSix() throws {
        let start = try zone.at(6, 10, 2)
        let wet = Set(0..<25)
        #expect(try sentence("en_GB", from: start, count: 40, wet: wet) == "Stops tomorrow at 03:00.")
        #expect(try sentence("cs_CZ", from: start, count: 40, wet: wet) == "Ustane zítra ve 3:00.")
        #expect(try sentence("en_GB", from: start, count: 40, wet: [25]) == "Dry until tomorrow.")
    }

    @Test(arguments: [("cs_CZ", "cs"), ("cs_US", "cs"), ("en_CZ", "en"), ("de_DE", "en"), ("sk_SK", "en")])
    func languageOfTheLocale(locale: String, language: String) {
        let words = Wording(for: Locale(identifier: locale))
        #expect(words.locale.identifier == language)
        #expect(words.bundle.bundleURL.lastPathComponent == "\(language).lproj")
    }
}
