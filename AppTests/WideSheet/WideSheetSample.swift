import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

/// A window of the drawings' table "Measured", with what it says about the sheet when no day is open.
struct SheetWindow: Sendable, CustomTestStringConvertible {
    let width, height: CGFloat
    var hasPlaces = false
    var isMac = false
    var bar: CGFloat = 0
    /// Upper end and height of the hours and of the ten days, in the window.
    let hours, days: (y: CGFloat, height: CGFloat)
    let column: CGFloat
    let form: DayForm.Kind

    var testDescription: String { "\(Int(width)) x \(Int(height))" }

    var stage: WideStage {
        WideStage(size: CGSize(width: width, height: height), hasPlacesOpen: hasPlaces, isMac: isMac, bar: bar)
    }

    static let all = [
        SheetWindow(
            width: 1194, height: 834, hasPlaces: true, hours: (330, 243), days: (591, 195), column: 53.4, form: .side),
        SheetWindow(width: 834, height: 1194, hours: (473, 330), days: (821, 325), column: 47.6, form: .place),
        SheetWindow(width: 744, height: 1133, hours: (449, 315), days: (782, 297), column: 49.4, form: .over),
        SheetWindow(
            width: 1133, height: 744, hasPlaces: true, hours: (240, 243), days: (501, 195), column: 47.3, form: .place),
        SheetWindow(
            width: 1024, height: 768, hasPlaces: true, hours: (264, 230), days: (512, 202), column: 47.2, form: .over),
        SheetWindow(
            width: 980, height: 760, isMac: true, hours: (256, 243), days: (517, 195), column: 62.2, form: .side),
        SheetWindow(
            width: 1000, height: 760, hasPlaces: true, isMac: true, hours: (256, 236), days: (510, 196), column: 45,
            form: .over),
        SheetWindow(
            width: 1440, height: 900, hasPlaces: true, isMac: true, hours: (356, 259), days: (633, 219), column: 76,
            form: .side),
        SheetWindow(width: 951, height: 669, bar: 84, hours: (200, 217), days: (435, 186), column: 50.9, form: .place),
    ]
}

/// English or Czech words, and how numbers are written there.
struct SheetLanguage: Sendable, CustomTestStringConvertible {
    let name: String

    var testDescription: String { name }

    var format: WeatherFormat {
        let choices = UnitChoices(wind: .metersPerSecond)
        return WeatherFormat(choices: choices, locale: Locale(identifier: name == "cs" ? "cs_CZ" : "en_GB"))
    }

    /// The tests run without the app, so its Czech texts are read from the catalogue.
    var bundle: Bundle { name == "cs" ? Self.czech : .main }

    static let all = [SheetLanguage(name: "en"), SheetLanguage(name: "cs")]

    private static let czech: Bundle = {
        let catalogue = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../../App/Resources/Localizable.xcstrings").standardized
        let folder = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/cs.lproj")
        guard let data = try? Data(contentsOf: catalogue),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = root["strings"] as? [String: [String: Any]] else { return .main }
        let texts = strings.compactMapValues { entry -> String? in
            let languages = entry["localizations"] as? [String: [String: Any]]
            return (languages?["cs"]?["stringUnit"] as? [String: Any])?["value"] as? String
        }
        guard let table = try? PropertyListSerialization.data(fromPropertyList: texts, format: .xml, options: 0),
              (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil,
              (try? table.write(to: folder.appending(path: "Localizable.strings"))) != nil else { return .main }
        return Bundle(url: folder) ?? .main
    }()
}

/// The weather of one mood as the sheet needs it.
struct SheetWeather {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let days: [ForecastDay]

    init(_ mood: SampleMood, now moment: Date? = nil) throws {
        let isFar = mood == .frost || mood == .midnightSun
        timeZone = try #require(TimeZone(identifier: isFar ? "Arctic/Longyearbyen" : "Europe/Prague"))
        let place = try #require(isFar
            ? Coordinate(latitude: 78.22, longitude: 15.65) : Coordinate(latitude: 50.09, longitude: 14.42))
        now = moment ?? mood.moment
        forecast = Forecast.sample(mood, at: place, date: now, timeZone: timeZone)
        days = Array(
            ForecastDay.unbroken(forecast.days?.value ?? [], timeZone: timeZone, now: now).prefix(10))
    }

    func words(_ language: SheetLanguage) -> [DayWords] {
        days.compactMap { day in
            day.forecast.map {
                DayWords(
                    date: day.date, day: $0, forecast: forecast, timeZone: timeZone, now: now,
                    format: language.format, bundle: language.bundle)
            }
        }
    }

    func plan(_ stage: WideStage, _ language: SheetLanguage, text: CGFloat = 1, note: CGFloat? = nil) -> SheetPlan {
        SheetPlan(
            stage: stage, text: text,
            contents: SheetPlan.Contents(now: stage.isNarrow ? 200 : 178, note: note),
            words: DayWidths(words(language), type: WideType(scale: text)))
    }

    func hours(_ stage: WideStage, _ language: SheetLanguage, line: CGFloat = 100, text: CGFloat = 1) -> WideHours {
        let running = now.addingTimeInterval(-3600)
        return WideHours(
            hours: (forecast.hours?.value ?? []).filter { $0.date > running },
            measured: forecast.measuredHours(at: now).filter { $0.date > running }, days: forecast.days?.value ?? [],
            timeZone: timeZone, now: now, page: stage.page, margin: stage.margin, line: line,
            type: WideType(scale: text), format: language.format, bundle: language.bundle)
    }
}
