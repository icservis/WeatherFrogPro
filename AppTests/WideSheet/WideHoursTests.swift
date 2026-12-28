import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct WideHoursTests {
    @Test(arguments: SheetWindow.all)
    func wholeHoursFillThePage(_ window: SheetWindow) throws {
        let hours = try SheetWeather(.sun).hours(window.stage, SheetLanguage(name: "en"))
        #expect(hours.dry.run.stops.count == 72)
        let column = hours.dry.run.grid.column
        let across = window.stage.page - hours.dry.run.grid.lead - 26
        #expect(abs((across / column) - (across / column).rounded()) < 0.001)
        #expect(column >= 26)
    }

    @Test(arguments: SampleMood.allCases, SheetLanguage.all)
    func wordsUnderTheHoursNeverTouch(_ mood: SampleMood, _ language: SheetLanguage) throws {
        for text in [1, 1.35] as [CGFloat] {
            let type = WideType(scale: text)
            for window in SheetWindow.all {
                let hours = try SheetWeather(mood).hours(window.stage, language, text: text)
                for (one, next) in zip(hours.words, hours.words.dropFirst()) {
                    let own = one.temperature.map {
                        type.hourWord.width(one.name) + 5 * text + type.strongHourWord.width($0)
                    } ?? type.strongHourWord.width(one.name)
                    #expect(one.x + own + 15 <= next.x, "\(one.name) and \(next.name)")
                }
                for (one, next) in zip(hours.labels, hours.labels.dropFirst()) {
                    let half = (type.small.width(one.text) + type.small.width(next.text)) / 2
                    #expect(next.x - one.x >= half, "\(one.text) and \(next.text)")
                }
            }
        }
    }

    @Test(arguments: [SampleMood.frost, .clearNight], SheetLanguage.all)
    func narrowHoursAreNamedAsDrawn(_ mood: SampleMood, _ language: SheetLanguage) throws {
        let stage = WideStage(size: CGSize(width: 680, height: 760), hasPlacesOpen: false, isMac: true)
        let hours = try SheetWeather(mood).hours(stage, language)
        let column = hours.dry.run.grid.column
        #expect(column < 26)
        // The hour after the running one is there, and every second one can carry its temperature.
        #expect(hours.labels[0].kind == .now)
        #expect(abs(hours.labels[1].x - hours.labels[0].x - column) < 0.01)
        let figures = hours.wet.figures.sorted()
        #expect(zip(figures, figures.dropFirst()).map { $1 - $0 }.min() == 2)
    }

    @Test func underNowStandsWhatIsMeasured() throws {
        let weather = try SheetWeather(.faintDrizzle)
        let hours = weather.hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        let (first, measured) = (hours.dry.run.stops[0].hour, weather.forecast.headline(at: weather.now))
        #expect(first.temperature == 5 && first.condition == .partlyCloudy)
        #expect(first.temperature == measured?.temperature && first.symbolName == measured?.symbolName)
    }

    @Test func everyDayAndItsPartsAreNamed() throws {
        let hours = try SheetWeather(.sun).hours(SheetWindow.all[0].stage, SheetLanguage(name: "cs"))
        #expect(hours.words.prefix(5).map(\.name) == ["Ráno", "Přes den", "Večer", "Sobota", "Ráno"])
    }

    @Test func theRainRowIsOpenOnlyWhileRainIsInSight() throws {
        let hours = try SheetWeather(.rain).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        let format = SheetLanguage(name: "en").format
        let stops = hours.dry.run.stops
        for first in 0..<(stops.count - hours.sight) {
            let isRain = stops[first..<(first + hours.sight)].contains {
                format.showsRain($0.hour.precipitationAmount)
            }
            #expect(hours.isWet(from: first) == isRain)
        }
        let dry = try SheetWeather(.dryWeek).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        #expect(!(0..<72).contains { dry.isWet(from: $0) })
        #expect(dry.spells.isEmpty)
    }

    @Test func theStripKeepsItsHeightWithRainAndWithout() throws {
        let hours = try SheetWeather(.rain).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        #expect(hours.height == WideHours.height(line: 100, text: 1))
        #expect(hours.wet.words + 20 <= hours.height + 0.5)
        #expect(hours.dry.words + 20 <= hours.height + 0.5)
        #expect(hours.wet.run.labels < hours.dry.run.labels)
        #expect(hours.spells.allSatisfy { $0.foot + 3 + 16 <= hours.wet.words + 0.5 })
    }

    @Test func sunriseAndSunsetStandAtTheirTime() throws {
        let hours = try SheetWeather(.sun).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        #expect(hours.labels.count { $0.kind == .sunrise } == 3)
        #expect(hours.labels.count { $0.kind == .sunset } == 3)
        #expect(hours.nights.count == 3)
        let polar = try SheetWeather(.midnightSun).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        #expect(polar.nights.isEmpty)
        #expect(polar.labels.allSatisfy { $0.kind == .now || $0.kind == .hour })
    }

    /// The sun rose at 4:53. At 4:41 that is still to come, at 5:41 the first hour begins after it, and what is left
    /// of the night would stand as a grey block at the edge of the sheet.
    @Test(arguments: [(2, 4), (3, 3)])
    func aNightThatIsOverLeavesNoShade(hour: Int, nights: Int) throws {
        let now = try Date("2026-06-12T0\(hour):41:00Z", strategy: .iso8601)
        let hours = try SheetWeather(.sun, now: now).hours(SheetWindow.all[0].stage, SheetLanguage(name: "en"))
        #expect(hours.nights.count == nights)
        #expect(hours.nights.allSatisfy { $0.upperBound > hours.dry.run.grid.lead })
        // A night that goes on at the first hour begins at the edge, not somewhere in the margin.
        #expect(hours.nights.allSatisfy { $0.lowerBound == 0 || $0.lowerBound > hours.dry.run.grid.lead })
    }

    // MARK: By hand

    /// From 18:00 in Prague on, with one day whose sun sets then.
    private func evening(
        sunset: TimeInterval, now: TimeInterval = 0, rain: [Int: Double] = [:], window: SheetWindow = .all[7],
        locale: String = "en_GB"
    ) throws -> WideHours {
        let start = try Date("2026-06-12T16:00:00Z", strategy: .iso8601)
        let wind = Wind(speed: 3, gust: nil, direction: 90)
        let hours = (0..<72).map { index in
            HourForecast(
                date: start.addingTimeInterval(Double(index) * 3600), condition: .cloudy, symbolName: "cloud",
                isDaylight: true, temperature: 10, feelsLike: 10, dewPoint: 2,
                precipitation: rain[index] == nil ? .none : .rain, precipitationChance: 0.5,
                precipitationAmount: rain[index] ?? 0, snowfall: 0, humidity: 0.8, pressure: 1000, cloudCover: 1,
                visibility: 9000, uvIndex: 0, wind: wind)
        }
        let day = DayForecast(
            date: start.addingTimeInterval(-18 * 3600), condition: .cloudy, symbolName: "cloud", high: 12, low: 5,
            precipitation: .none, precipitationChance: 0, precipitationAmount: 0, snowfall: 0, uvIndex: 1, wind: wind,
            sun: SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: start.addingTimeInterval(sunset), dusk: nil))
        let stage = window.stage
        return WideHours(
            hours: hours, measured: hours, days: [day], timeZone: try #require(TimeZone(identifier: "Europe/Prague")),
            now: start.addingTimeInterval(now), page: stage.page, margin: stage.margin, line: 100,
            type: WideType(scale: 1), format: WeatherFormat(locale: Locale(identifier: locale)))
    }

    /// The sun close after now steps aside, and neither hides the other.
    @Test(arguments: SheetWindow.all, ["en_GB", "en_US"])
    func nowAndTheSunStandBesideEachOther(_ window: SheetWindow, _ locale: String) throws {
        let type = WideType(scale: 1)
        for minute in 6..<120 {
            let labels = try evening(sunset: Double(minute) * 60, now: 5 * 60, window: window, locale: locale).labels
            #expect(labels[0].kind == .now && labels.count { $0.kind == .sunset } == 1, "\(minute)")
            for (one, next) in zip(labels, labels.dropFirst()) {
                let half = (type.smallStrong.width(one.text) + type.smallStrong.width(next.text)) / 2
                #expect(next.x - one.x >= half, "\(minute): \(one.text) and \(next.text)")
            }
        }
        // Gone long ago.
        #expect(try !evening(sunset: 5 * 60, now: 50 * 60, window: window).labels.contains { $0.kind == .sunset })
    }

    /// 0.04 mm has no column and is written as zero.
    @Test func theSumIsThatOfTheColumns() throws {
        #expect(try evening(sunset: 0, rain: [5: 0.04, 6: 2, 7: 1, 8: 0.04]).spells.map(\.amount) == ["3.0 mm"])
        #expect(try evening(sunset: 0, rain: [5: 0.04, 6: 0.04, 7: 0.04]).spells.isEmpty)
    }
}
