import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct AlertTextTests {
    private let zone: TestZone

    init() throws { zone = try TestZone("Europe/Prague") }

    private func text(_ alert: WeatherAlert, _ locale: String) -> String {
        alert.text(format(locale), timeZone: zone.timeZone)
    }

    @Test(arguments: [
        (.rain, 2, 15, "Rain from 15:00, about 4 mm.", "Déšť od 15:00, asi 4 mm."),
        (.heavyRain, 3, 15, "Heavy rain from 15:00, about 4 mm.", "Silný déšť od 15:00, asi 4 mm."),
        (.snow, 2, 15, "Snow from 15:00, about 4 mm of water.", "Sněžení od 15:00, asi 4 mm vody."),
        (.heavySnow, 3, 15, "Heavy snow from 15:00, about 4 mm of water.",
         "Husté sněžení od 15:00, asi 4 mm vody."),
        (.thunderstorm, 3, 18, "Thunderstorm at 18:00.", "Bouřka v 18:00."),
        (.thunderstorm, 3, 14, "Thunderstorm at 14:00.", "Bouřka ve 14:00."),
        (.thunderstorm, 4, 18, "Severe storm at 18:00.", "Silná bouřka v 18:00."),
        (.thunderstorm, 4, 22, "Severe storm at 22:00.", "Silná bouřka ve 22:00."),
        (.ice, 3, 5, "Freezing rain from 05:00.", "Mrznoucí déšť od 05:00."),
    ] as [(WeatherAlert.Kind, Int, Int, String, String)])
    func sentences(kind: WeatherAlert.Kind, level: Int, hour: Int, english: String, czech: String) throws {
        let alert = WeatherAlert(kind: kind, level: level, start: try zone.at(6, 10, hour), amount: 3.6)
        #expect(text(alert, "en_GB") == english)
        #expect(text(alert, "cs_CZ") == czech)
    }

    @Test(arguments: [
        (.rain, .heavyRain, "Rain from 14:00, heavy from 18:00, about 4 mm.",
         "Déšť od 14:00, silný od 18:00, asi 4 mm."),
        (.rain, .snow, "Rain from 14:00, snow from 18:00, about 4 mm of water.",
         "Déšť od 14:00, sněžení od 18:00, asi 4 mm vody."),
        (.rain, .heavySnow, "Rain from 14:00, heavy snow from 18:00, about 4 mm of water.",
         "Déšť od 14:00, husté sněžení od 18:00, asi 4 mm vody."),
        (.snow, .heavySnow, "Snow from 14:00, heavy from 18:00, about 4 mm of water.",
         "Sněžení od 14:00, husté od 18:00, asi 4 mm vody."),
        (.snow, .rain, "Snow from 14:00, rain from 18:00, about 4 mm of water.",
         "Sněžení od 14:00, déšť od 18:00, asi 4 mm vody."),
        (.snow, .heavyRain, "Snow from 14:00, heavy rain from 18:00, about 4 mm of water.",
         "Sněžení od 14:00, silný déšť od 18:00, asi 4 mm vody."),
        (.thunderstorm, .thunderstorm, "Thunderstorm at 14:00, severe from 18:00.",
         "Bouřka ve 14:00, silná od 18:00."),
        // The same word on both sides needs no second time.
        (.rain, .rain, "Rain from 14:00, about 4 mm.", "Déšť od 14:00, asi 4 mm."),
    ] as [(WeatherAlert.Kind, WeatherAlert.Kind, String, String)])
    func turns(from: WeatherAlert.Kind, to: WeatherAlert.Kind, english: String, czech: String) throws {
        let alert = WeatherAlert(
            kind: to, level: 4, start: try zone.at(6, 10, 14), worstAt: try zone.at(6, 10, 18),
            opening: .init(kind: from, level: 1), amount: 3.6)
        #expect(text(alert, "en_GB") == english)
        #expect(text(alert, "cs_CZ") == czech)
    }

    @Test(arguments: [
        (.rain, "Heavier rain from 18:00, about 2 mm.", "Silnější déšť od 18:00, asi 2 mm."),
        (.snow, "Heavier snow from 18:00, about 2 mm of water.", "Silnější sněžení od 18:00, asi 2 mm vody."),
    ] as [(WeatherAlert.Kind, String, String)])
    func rises(kind: WeatherAlert.Kind, english: String, czech: String) throws {
        let alert = WeatherAlert(
            kind: kind, level: 2, start: try zone.at(6, 10, 14), worstAt: try zone.at(6, 10, 18),
            opening: .init(kind: kind, level: 1), amount: 3.6, amountFromWorst: 2).fromItsWorst
        #expect(text(alert, "en_GB") == english)
        #expect(text(alert, "cs_CZ") == czech)
    }

    @Test func gusts() throws {
        let alert = WeatherAlert(kind: .stormWind, level: 3, start: try zone.at(6, 10, 16), gust: 25)
        #expect(text(alert, "en_CZ") == "Gusts up to 25 m/s from 16:00.")
        #expect(text(alert, "cs_CZ") == "Nárazy větru až 25 m/s od 16:00.")
        #expect(text(alert, "en_GB") == "Gusts up to 56 mph from 16:00.")
    }

    @Test func amounts() throws {
        func rain(_ amount: Double) throws -> WeatherAlert {
            WeatherAlert(kind: .rain, level: 1, start: try zone.at(6, 10, 15), amount: amount)
        }
        #expect(text(try rain(0.5), "en_GB") == "Rain from 15:00, about 1 mm.")
        #expect(text(try rain(23.4), "en_GB") == "Rain from 15:00, about 23 mm.")
        // A narrow no-break space stands before "PM".
        #expect(text(try rain(5.08), "en_US") == "Rain from 3\u{202F}PM, about 0.20 in.")
    }

    @Test func twelveHourClockInCzech() throws {
        let storm = WeatherAlert(kind: .thunderstorm, level: 3, start: try zone.at(6, 10, 15))
        let text = text(storm, "cs_CZ@hours=h12")
        // By the hour shown, and with one full stop after "odp.".
        #expect(text.hasPrefix("Bouřka ve 3"))
        #expect(text.hasSuffix(".") && !text.hasSuffix(".."))
    }

    @Test(arguments: ["en_GB", "cs_CZ", "de_DE"])
    func officialWarningsAreQuoted(locale: String) throws {
        let warning = madeWarning("Extreme Wärme – Stufe 2")
        let alert = WeatherAlert(kind: .officialWarning, level: 2, start: .distantPast, warning: warning)
        #expect(text(alert, locale) == "Extreme Wärme – Stufe 2\nPraha\nSample Agency")
        #expect(alert.link == warning.detailsURL)
    }
}
