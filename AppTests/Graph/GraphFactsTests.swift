import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// What the chart says has to be true, not only to have its place.
struct GraphFactsTests {
    private static let stage = GraphLayoutTests.stages[0]

    private static func calendar(_ zone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    /// The hour that stands over a label.
    private func spot(_ label: GraphLayout.Label, _ layout: GraphLayout) throws -> GraphLayout.Spot {
        try #require(layout.spot(at: label.frame.midX))
    }

    // MARK: Clocks and days

    /// None of these zones has the clock of the Mac that tests, and all lie on other sides of its midnight.
    @Test(arguments: ["Asia/Tokyo", "Pacific/Honolulu", "Pacific/Kiritimati"])
    func hoursAndDaysAreThoseOfThePlace(_ name: String) throws {
        let zone = try #require(TimeZone(identifier: name))
        let calendar = Self.calendar(zone)
        let place = try #require(Coordinate(latitude: 35, longitude: 139))
        let now = try Date("2026-06-12T08:20:00Z", strategy: .iso8601)
        let layout = try GraphLayoutTests.chart(
            .sample(.sun, at: place, date: now, timeZone: zone), zone: zone, now: now, stage: Self.stage)
        #expect(layout.hours.count > 8)
        for label in layout.hours.dropFirst() {
            #expect(calendar.component(.hour, from: try spot(label, layout).hour.date) == Int(label.text))
        }
        let weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        #expect(layout.days.count >= 3)
        for day in layout.days where day.label.text != "Today" {
            let weekday = weekdays[calendar.component(.weekday, from: try spot(day.label, layout).hour.date) - 1]
            #expect(day.label.text.hasPrefix(weekday), "\(day.label.text) over \(weekday)")
        }
    }

    @Test(arguments: [
        ("Asia/Kolkata", "en_GB", ":30"), ("America/St_Johns", "en_US", ":30"), ("Asia/Kathmandu", "en_GB", ":45"),
        ("Asia/Kathmandu", "cs_CZ", ":45"),
    ])
    func placesHalfAnHourOffKeepTheirMinutes(_ name: String, _ language: String, _ minutes: String) throws {
        let zone = try #require(TimeZone(identifier: name))
        let place = try #require(Coordinate(latitude: 28, longitude: 85))
        let now = try Date("2026-06-12T08:20:00Z", strategy: .iso8601)
        let forecast = Forecast.sample(at: place, date: now)
        for stage in GraphLayoutTests.stages + GraphLayoutTests.larger + GraphLayoutTests.stacked {
            let layout = try GraphLayoutTests.chart(forecast, zone: zone, now: now, language: language, stage: stage)
            #expect(layout.hours.dropFirst().allSatisfy { $0.text.contains(minutes) })
            GraphLayoutTests().check(layout, stage)
        }
    }

    @Test func onlyTheRunningHourIsNow() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage)
        #expect(layout.startsNow)
        #expect(layout.hours.first?.text == "Now")
        // A forecast that begins later.
        let later = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Array($0.dropFirst(4)) }
        #expect(!later.startsNow)
        #expect(later.hours.first?.text != "Now")
        #expect(!later.days.contains { $0.label.text == "Today" })
    }

    @Test(arguments: SampleMood.allCases)
    func everyDayOfTwelveHoursHasANameThatCanBeRead(_ mood: SampleMood) throws {
        let zone = try #require(TimeZone(identifier: GraphLayoutTests.towns[mood.townKey]?.zone ?? ""))
        let calendar = Self.calendar(zone)
        for stage in GraphLayoutTests.stages + GraphLayoutTests.larger + GraphLayoutTests.stacked {
            for isDark in [false, true] {
                let layout = try GraphLayoutTests.layout(mood, stage: stage, isDark: isDark)
                let inks = SkyInk(sky: layout.sky, stage: stage)
                #expect(layout.days.allSatisfy {
                    inks.contrast($0.ink, $0.label.frame, on: $0.shade) >= SkyInk.enough
                }, "\(stage.size), \(stage.type), dark: \(isDark)")
                let days = Dictionary(grouping: layout.spots) { calendar.startOfDay(for: $0.hour.date) }
                for (day, spots) in days where (spots.last?.slot ?? 0) - (spots.first?.slot ?? 0) >= 12 {
                    let room = (spots.first?.point.x ?? 0) - 3...(spots.last?.point.x ?? 0) + 5
                    #expect(
                        layout.days.contains { room.contains($0.label.frame.midX) },
                        "\(day) in \(stage.size), \(stage.type), dark: \(isDark)")
                }
            }
        }
    }

    // MARK: Rain, wind, night

    /// Two hours, a dry one and one more hour of rain, then snow or nothing.
    private static func wet(_ hours: [HourForecast], kinds: [PrecipitationKind]) -> [HourForecast] {
        let amounts = [10: 2.0, 11: 4, 13: 1]
        return hours.enumerated().map { index, hour in
            let amount = amounts[index] ?? 0
            let kind = amount > 0 ? kinds[index % kinds.count] : .none
            return hour.with(precipitation: kind, amount: amount)
        }
    }

    @Test func aSpellWithAShortBreakSaysTheSumOfBothParts() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: [.rain]) }
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        #expect(layout.sums.map(\.text) == [format.rainAmount(7)])
    }

    @Test func columnsAreAsLongAsTheirRain() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: [.rain]) }
        #expect(layout.bars.map(\.midX) == [10, 11, 13].map { Self.stage.x($0) })
        #expect(layout.bars.map(\.height) == [0.5, 1, 0.25].map { $0 * Self.stage.rainRoom })
    }

    @Test(arguments: [
        ([PrecipitationKind.snow], true), ([.rain], false), ([.sleet], false), ([.hail], false),
        ([.snow, .rain], false),
    ])
    func onlySnowIsSnow(_ kinds: [PrecipitationKind], _ isSnow: Bool) throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: kinds) }
        #expect(layout.isSnow == isSnow)
    }

    @Test func arrowsPointWhereTheWindBlowsTo() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage)
        #expect(layout.winds.count > 8)
        for mark in layout.winds {
            let wind = try #require(layout.spots.min {
                abs($0.point.x - mark.label.frame.midX) < abs($1.point.x - mark.label.frame.midX)
            }).hour.wind
            let turn = try #require(mark.turn)
            // The label with its arrow stands about its hour, so the next hour may be the nearest one.
            let away = abs((turn - wind.direction).truncatingRemainder(dividingBy: 360))
            #expect(abs(away - 180) < 20, "\(turn) for \(wind.direction)")
        }
    }

    @Test func nightsLieOverTheDarkHours() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage)
        #expect(layout.nights.count == 3)
        for spot in layout.spots {
            let isNight = layout.nights.contains { $0.contains(spot.point.x) }
            // An hour in which the sun rises or sets is both.
            let isEdge = layout.nights.contains {
                min(abs($0.lowerBound - spot.point.x), abs($0.upperBound - spot.point.x)) <= Self.stage.hourWidth
            }
            #expect(isEdge || isNight != spot.hour.isDaylight, "\(spot.slot)")
        }
    }

    @Test func aSymbolShowsTheRainNearIt() throws {
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { hours in
            hours.enumerated().map { index, hour in
                let isWet = index == 11
                return hour.with(
                    precipitation: isWet ? .rain : PrecipitationKind.none, amount: isWet ? 3 : 0,
                    symbol: isWet ? "cloud.rain" : "cloud")
            }
        }
        let rainy = layout.symbols.filter { $0.name == "cloud.rain" }
        #expect(rainy.count == 1)
        #expect(rainy.allSatisfy { abs($0.slot - 11) <= 3 })
    }

    // MARK: Figures

    /// One figure for a day in which nothing changes, not one after the other.
    @Test(arguments: [0.0, 21])
    func aLevelLineSaysItsTemperatureOnceADay(_ temperature: Double) throws {
        for stage in GraphLayoutTests.stages + GraphLayoutTests.stacked {
            let layout = try GraphLayoutTests.layout(.sun, stage: stage) { hours in
                hours.map { $0.with(temperature: temperature) }
            }
            #expect((3...4).contains(layout.figures.count), "\(layout.figures.count) in \(stage.size)")
        }
    }

    // MARK: Reading

    @Test func wordsStepAsideForTheReadingLine() {
        let font = GraphFont(size: 13, weight: .medium)
        let label = GraphLayout.Label(text: "15", font: font, frame: CGRect(x: 100, y: 0, width: 20, height: 16))
        #expect([96, 110, 124].allSatisfy { GraphLayout.crosses($0, label) })
        #expect(![90, 130].contains { GraphLayout.crosses($0, label) })
    }

    private func reading(
        _ slot: Int, _ layout: GraphLayout, zone: String = "Europe/Prague", current: CurrentWeather? = nil,
        outlook: String? = nil, language: String = "en_GB"
    ) throws -> GraphReading {
        let spot = try #require(layout.spots.first { $0.slot == slot })
        return GraphReading(
            spot.hour, isFirst: slot == 0, current: current, layout: layout, outlook: outlook,
            timeZone: try #require(TimeZone(identifier: zone)),
            format: WeatherFormat(locale: Locale(identifier: language)))
    }

    @Test(arguments: [
        (PrecipitationKind.rain, "Rain"), (.snow, "Snow"), (.sleet, "Sleet"), (.mixed, "Sleet"), (.hail, "Hail"),
        (.unknown, "Rain"),
    ])
    func everyHourIsNamedByWhatFallsInIt(_ kind: PrecipitationKind, _ name: String) throws {
        // Whatever falls in the other hours.
        for other in [PrecipitationKind.rain, .snow] {
            let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { hours in
                Self.wet(hours, kinds: [other]).enumerated().map { index, hour in
                    index == 11 ? hour.with(precipitation: kind, amount: 4) : hour
                }
            }
            #expect(try reading(11, layout).rain.name == name)
        }
    }

    @Test func aDryHourIsNamedByTheWholeChart() throws {
        let snow = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: [.snow]) }
        #expect(try reading(20, snow).rain.name == "Snow")
        let rain = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: [.snow, .rain]) }
        #expect(try reading(20, rain).rain.name == "Rain")
    }

    @Test func theReadoutSaysTheHourOfThePlace() throws {
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        let layout = try GraphLayoutTests.layout(.sun, stage: Self.stage) { Self.wet($0, kinds: [.rain]) }
        let hour = try #require(layout.spots.first { $0.slot == 11 }).hour
        // The sunny Friday begins at nine, so this is eight in the evening.
        let evening = try reading(11, layout)
        #expect(evening.time == "Fri 20:00")
        #expect(evening.temperature == format.temperature(hour.temperature))
        #expect(evening.condition == String(localized: hour.condition.name))
        #expect(evening.isWet)
        #expect(evening.rain.value == "\(format.rainAmount(4)), \(format.percent(hour.precipitationChance))")
        #expect(evening.wind?.value.hasPrefix(format.windSpeed(hour.wind.speed)) == true)
        // The same moment in Tokyo is the next morning.
        #expect(try reading(11, layout, zone: "Asia/Tokyo").time == "Sat 03:00")
        let dry = try reading(20, layout)
        #expect(!dry.isWet)
        #expect(dry.rain.value == format.rainAmount(0))
    }

    @Test func theRunningHourSaysWhatIsMeasured() throws {
        let place = try #require(GraphLayoutTests.towns["prague"]?.place)
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let mood = SampleMood.sun
        let forecast = Forecast.sample(mood, at: place, date: mood.moment, timeZone: zone)
        let current = try #require(forecast.current).value
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        let layout = try GraphLayoutTests.layout(mood, stage: Self.stage) { Self.wet($0, kinds: [.none]) }
        #expect(try reading(0, layout, current: current).time == "Now")
        #expect(try reading(0, layout, current: current).temperature == format.temperature(current.temperature))
        // Another hour is a forecast and no measurement.
        let later = try #require(layout.spots.first { $0.slot == 9 }).hour
        #expect(try reading(9, layout, current: current).temperature == format.temperature(later.temperature))
    }

    @Test func aDryChartSaysHowLongItStaysDry() throws {
        let words = "Dry for the next 7 days"
        let dry = try GraphLayoutTests.layout(.sun, stage: Self.stage) { hours in
            hours.map { $0.with(precipitation: PrecipitationKind.none, amount: 0) }
        }
        #expect(try reading(0, dry, outlook: words).rain == GraphReading.Row(name: "", value: words))
        #expect(try reading(5, dry, outlook: words).rain.name == "Rain")
    }
}

extension HourForecast {
    func with(
        temperature: Double? = nil, precipitation: PrecipitationKind? = nil, amount: Double? = nil,
        symbol: String? = nil
    ) -> HourForecast {
        HourForecast(
            date: date, condition: condition, symbolName: symbol ?? symbolName, isDaylight: isDaylight,
            temperature: temperature ?? self.temperature, feelsLike: feelsLike, dewPoint: dewPoint,
            precipitation: precipitation ?? self.precipitation, precipitationChance: precipitationChance,
            precipitationAmount: amount ?? precipitationAmount, snowfall: snowfall, humidity: humidity,
            pressure: pressure, cloudCover: cloudCover, visibility: visibility, uvIndex: uvIndex, wind: wind)
    }
}
