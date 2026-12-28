import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// Nothing on the chart may lie on anything else, whatever the weather, the language and the window.
struct GraphLayoutTests {
    struct Look: Sendable, CustomTestStringConvertible {
        let mood: SampleMood
        let language: String

        var testDescription: String { "\(mood), \(language)" }
        static let all = SampleMood.allCases.flatMap { mood in
            // 24 hours, 24 hours with long names, and 12 hours with Fahrenheit and inches.
            ["en_GB", "cs_CZ", "en_US"].map { Look(mood: mood, language: $0) }
        }
    }

    static let towns: [String: (name: String, place: Coordinate?, zone: String)] = [
        "prague": ("Prague", Coordinate(latitude: 50.0755, longitude: 14.4378), "Europe/Prague"),
        "brno": ("Brno", Coordinate(latitude: 49.1951, longitude: 16.6068), "Europe/Prague"),
        "seville": ("Seville", Coordinate(latitude: 37.3891, longitude: -5.9845), "Europe/Madrid"),
        "reykjavik": ("Reykjavík", Coordinate(latitude: 64.1466, longitude: -21.9426), "Atlantic/Reykjavik"),
        "longyearbyen": ("Longyearbyen", Coordinate(latitude: 78.2232, longitude: 15.6267), "Arctic/Longyearbyen"),
        "tokyo": ("Tokyo", Coordinate(latitude: 35.6762, longitude: 139.6503), "Asia/Tokyo"),
    ]

    /// A phone on its side, the smallest and the largest one, a tablet both ways and a large window.
    static let stages: [GraphStage] = [
        ((874, 402), 62), ((667, 375), 0), ((956, 440), 62), ((1194, 834), 0), ((834, 1194), 0), ((744, 1133), 0),
        ((980, 760), 0), ((1440, 900), 0), ((620, 520), 0), ((560, 480), 0),
        // The smallest phone, and larger ones with their display zoomed.
        ((693, 320), 48), ((568, 320), 0),
    ].map { size, inset in
        GraphStage(size: CGSize(width: size.0, height: size.1), margin: CGFloat(inset), typeSize: .large)
    } + [barred]
    /// A low window with a title bar.
    private static let barred = GraphStage(
        size: CGSize(width: 900, height: 420), margin: 0, typeSize: .large, bar: 32)
    static let larger: [GraphStage] = [DynamicTypeSize.xSmall, .xLarge, .xxLarge, .xxxLarge].flatMap { type in
        [
            GraphStage(size: CGSize(width: 874, height: 402), margin: 62, typeSize: type),
            GraphStage(size: CGSize(width: 667, height: 375), margin: 0, typeSize: type),
            GraphStage(size: CGSize(width: 1194, height: 834), margin: 0, typeSize: type),
            GraphStage(size: CGSize(width: 560, height: 480), margin: 0, typeSize: type),
            GraphStage(size: CGSize(width: 693, height: 320), margin: 48, typeSize: type),
        ]
    }
    static let stacked: [GraphStage] = [
        DynamicTypeSize.large, .accessibility1, .accessibility3, .accessibility5,
    ].flatMap { type in
            [402, 667, 874, 1194].map { width in
                let height = GraphStage.stackedHeight(type)
                return GraphStage(size: CGSize(width: width, height: height), margin: 0, typeSize: type)
            }
        }.filter { $0.kind == .stacked }

    static func layout(
        _ mood: SampleMood, language: String = "en_GB", stage: GraphStage, isDark: Bool = false,
        weather: SkyWeather? = nil, change: ([HourForecast]) -> [HourForecast] = { $0 }
    ) throws -> GraphLayout {
        let town = try #require(towns[mood.townKey])
        let place = try #require(town.place)
        let zone = try #require(TimeZone(identifier: town.zone))
        return try chart(
            .sample(mood, at: place, date: mood.moment, timeZone: zone), town: town.name, zone: zone, now: mood.moment,
            language: language, stage: stage, isDark: isDark, weather: weather, change: change)
    }

    /// The chart of any forecast.
    static func chart(
        _ forecast: Forecast, town: String = "Prague", zone: TimeZone, now: Date, language: String = "en_GB",
        stage: GraphStage, isDark: Bool = false, weather: SkyWeather? = nil,
        change: ([HourForecast]) -> [HourForecast] = { $0 }
    ) throws -> GraphLayout {
        let format = WeatherFormat(locale: Locale(identifier: language))
        let hours = change(try #require(forecast.hours).value)
        let days = forecast.days?.value ?? []
        let meteogram = try #require(Meteogram(
            hours: hours, days: days, timeZone: zone, now: now))
        let first = try #require(hours.first)
        return GraphLayout(
            meteogram: meteogram, place: forecast.place, days: days,
            backdrop: Backdrop(
                condition: first.condition, temperature: first.temperature, isDaylight: first.isDaylight),
            weather: weather, isDark: isDark, stage: stage, title: town, format: format, timeZone: zone, now: now,
            words: GraphLayout.Words(
                now: language.hasPrefix("cs") ? "Teď" : "Now", today: language.hasPrefix("cs") ? "Dnes" : "Today"))
    }

    /// Everything that could lie on something else, with its name.
    func pieces(_ layout: GraphLayout) -> [(name: String, frame: CGRect)] {
        var pieces: [(String, CGRect)] = []
        if layout.stage.kind != .stacked { pieces.append(("title", layout.title.label.frame)) }
        pieces += layout.days.map { ("day \($0.label.text)", $0.label.frame) }
        pieces += layout.figures.map { ("figure \($0.text)", $0.frame) }
        pieces += layout.hours.map { ("hour \($0.text)", $0.frame) }
        pieces += layout.sums.map { ("sum \($0.text)", $0.frame) }
        pieces += layout.symbols.map { symbol in
            ("symbol \(symbol.slot)", CGRect(
                x: symbol.center.x - 12, y: symbol.center.y - 11, width: 24, height: 22))
        }
        for wind in layout.winds {
            let arrow = CGRect(x: wind.arrow.x - 6, y: wind.arrow.y - 6, width: 12, height: 12)
            pieces.append((
                "wind \(wind.label.text)", wind.turn == nil ? wind.label.frame : wind.label.frame.union(arrow)))
        }
        return pieces
    }

    func check(_ layout: GraphLayout, _ stage: GraphStage) {
        let pieces = pieces(layout)
        for (index, one) in pieces.enumerated() {
            #expect(one.frame.minX >= stage.margin - 0.5, "\(one) in \(stage.size), \(stage.type)")
            #expect(one.frame.maxX <= stage.size.width - min(stage.margin, 20) + 0.5, "\(one) in \(stage.size)")
            #expect(one.frame.minY >= 0 && one.frame.maxY <= stage.size.height, "\(one) in \(stage.size)")
            for other in pieces.dropFirst(index + 1) {
                #expect(
                    !one.frame.insetBy(dx: 0.5, dy: 1.5).intersects(other.frame.insetBy(dx: 0.5, dy: 1.5)),
                    "\(one) on \(other) in \(stage.size), \(stage.type)")
            }
        }
        // Columns and figures keep to their rows.
        for sum in layout.sums {
            #expect(layout.bars.allSatisfy { !$0.intersects(sum.frame) }, "\(sum.text) on its rain")
            #expect(sum.frame.maxY <= stage.wind + 1, "\(sum.text) on the wind in \(stage.type)")
        }
        for figure in layout.figures {
            // The line is five points thick.
            let edge = layout.line.lowest(figure.frame.minX...figure.frame.maxX)
            #expect(figure.frame.minY + 1 >= edge, "\(figure.text) on the line")
        }
        for symbol in layout.symbols {
            let edges = stride(from: symbol.center.x - 11, through: symbol.center.x + 11, by: 1).map(layout.line.y(at:))
            #expect(edges.allSatisfy { symbol.center.y + 9 < $0 }, "symbol \(symbol.slot) on the line")
        }
    }

    @Test(arguments: SampleMood.allCases)
    func aTitleBarCoversNothing(_ mood: SampleMood) throws {
        let layout = try Self.layout(mood, stage: Self.barred)
        #expect(Self.barred.kind == .side)
        #expect(Self.barred.button.y >= 32)
        #expect(pieces(layout).allSatisfy { $0.frame.minY >= 32 })
    }

    @Test(arguments: Look.all)
    func nothingLiesOnAnythingElse(_ look: Look) throws {
        for stage in Self.stages + Self.larger + Self.stacked {
            check(try Self.layout(look.mood, language: look.language, stage: stage), stage)
        }
    }

    @Test(arguments: [(-40.0, 50.0), (-40, -39), (0, 0), (49, 50), (-10, 30)])
    func everyRangeOfTemperaturesFits(_ from: Double, _ to: Double) throws {
        for stage in Self.stages + Self.larger + Self.stacked {
            let layout = try Self.layout(.sun, stage: stage) { hours in
                let all = hours.prefix(72).map(\.temperature)
                let (low, high) = (all.min() ?? 0, all.max() ?? 1)
                return hours.map { hour in
                    hour.with(temperature: (from + (hour.temperature - low) / (high - low) * (to - from)).rounded())
                }
            }
            check(layout, stage)
            // The calm line may pass the warmest and the coldest hour by half a degree.
            let half = (stage.low - stage.top) * 0.5 / max(9, to - from) + 0.01
            #expect(layout.spots.allSatisfy { (stage.top - half...stage.low + half).contains($0.point.y) })
        }
    }

    @Test(arguments: Look.all.filter { $0.language != "en_US" })
    func everyNameCanBeRead(_ look: Look) throws {
        for isDark in [false, true] {
            for stage in Self.stages {
                let layout = try Self.layout(look.mood, language: look.language, stage: stage, isDark: isDark)
                let inks = SkyInk(sky: layout.sky, stage: stage)
                for name in layout.days + [layout.title] {
                    let contrast = inks.contrast(name.ink, name.label.frame, on: name.shade)
                    #expect(
                        contrast >= SkyInk.enough,
                        "\(contrast): \(name.label.text) in \(stage.size), dark: \(isDark)")
                }
            }
        }
    }

    /// Whatever the hour at which the page is opened.
    @Test(arguments: SampleMood.allCases)
    func everyNameCanBeReadAtAnyHour(_ mood: SampleMood) throws {
        let town = try #require(Self.towns[mood.townKey])
        let place = try #require(town.place)
        let zone = try #require(TimeZone(identifier: town.zone))
        for hour in 0..<24 {
            let now = mood.moment.addingTimeInterval(Double(hour) * 3600)
            let forecast = Forecast.sample(mood, at: place, date: now, timeZone: zone)
            for stage in [Self.stages[0], Self.stages[1]] {
                for isDark in [false, true] {
                    let layout = try Self.chart(
                        forecast, town: town.name, zone: zone, now: now, stage: stage, isDark: isDark)
                    let inks = SkyInk(sky: layout.sky, stage: stage)
                    for name in layout.days + [layout.title] {
                        let contrast = inks.contrast(name.ink, name.label.frame, on: name.shade)
                        #expect(contrast >= SkyInk.enough, "\(contrast): \(name.label.text), \(hour) h, \(stage.size)")
                    }
                }
            }
        }
    }

    /// The numbers of the drawing, on the phone it was drawn for.
    @Test func theSunnyChartStandsAsDrawn() throws {
        let stage = Self.stages[0]
        let layout = try Self.layout(.sun, stage: stage)
        #expect(stage.first == 264 && stage.last == 799)
        #expect(stage.top == 98 && stage.low == 210)
        #expect(stage.hours == 250 && stage.rain == 272 && stage.wind == 332)
        #expect(layout.days.map(\.label.text) == ["Today", "Saturday", "Sun", "Mon"])
        #expect(layout.figures.map(\.text) == ["27°", "15°", "29°", "16°", "24°", "12°"])
        #expect(layout.hours.map(\.text) == ["Now", "15", "21", "3", "9", "15", "21", "3", "9", "15", "21", "3"])
        #expect(layout.sums.count == 2)
        #expect(layout.symbols.count == 11)
    }

    @Test func clocksOfTwelveHoursSayWhichHalf() throws {
        let layout = try Self.layout(.sun, language: "en_US", stage: Self.stages[0])
        #expect(layout.hours.dropFirst().allSatisfy { $0.text.hasSuffix("AM") || $0.text.hasSuffix("PM") })
    }

    @Test func missingHoursAreAGap() throws {
        let layout = try Self.layout(.missingHours, stage: Self.stages[0])
        #expect(layout.line.pieces.count > 1)
        #expect(layout.line.pieces.map(\.count).reduce(0, +) == layout.spots.count)
        let slots = layout.spots.map(\.slot)
        let missing = try #require((0..<72).first { !slots.contains($0) })
        #expect(layout.spot(at: layout.stage.x(Double(missing))) == nil)
        // The keys step over it.
        #expect(layout.spot(1, from: missing - 1)?.slot == slots.first { $0 > missing })
    }

    /// There the ground has no colour, and half a word on each would look like a fault. Only a large window keeps to
    /// the hour itself.
    @Test func noTemperatureStandsAtAGap() throws {
        let stages = Self.stages + HourStageTests.Window.all.map { $0.stage().graph }
        for stage in stages where stage.kind != .wide {
            let layout = try Self.layout(.missingHours, stage: stage)
            #expect(!layout.line.gaps.isEmpty && !layout.figures.isEmpty)
            for figure in layout.figures {
                let width = figure.frame.minX...figure.frame.maxX
                #expect(!layout.line.gaps.contains { $0.overlaps(width) }, "\(figure.text) in \(stage.size)")
            }
        }
    }

    /// Where three o'clock comes twice as well as where two o'clock does.
    @Test(arguments: ["Europe/Prague", "Europe/Helsinki", "Europe/Athens", "America/New_York"])
    func daysThatLoseOrGainAnHourKeepTheirLength(_ name: String) throws {
        let zone = try #require(TimeZone(identifier: name))
        let place = try #require(Coordinate(latitude: 50.0755, longitude: 14.4378))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let days = name.hasPrefix("America")
            ? [("2026-03-07T13:20:00Z", 23), ("2026-10-31T13:20:00Z", 25)]
            : [("2026-03-28T08:20:00Z", 23), ("2026-10-24T08:20:00Z", 25)]
        for (moment, length) in days {
            let now = try Date(moment, strategy: .iso8601)
            let forecast = Forecast.sample(.sun, at: place, date: now, timeZone: zone)
            for language in ["en_GB", "en_US"] {
                for stage in Self.stages + Self.larger {
                    check(try Self.chart(forecast, zone: zone, now: now, language: language, stage: stage), stage)
                }
            }
            let layout = try Self.chart(forecast, zone: zone, now: now, stage: Self.stages[0])
            let sunday = layout.spots.filter { calendar.component(.weekday, from: $0.hour.date) == 1 }
            #expect(sunday.count == length)
            #expect(layout.spots.map(\.slot) == Array(0..<72))
            // The labels keep to the clock and not to the count of hours.
            let hours = layout.hours.dropFirst().map(\.text)
            // Every six hours in turn, but where it is spring in Finland three o'clock is left out.
            #expect(hours.count >= 10)
            #expect(hours.allSatisfy(["3", "9", "15", "21"].contains))
            #expect(zip(hours, hours.dropFirst()).allSatisfy { $0 != $1 })
        }
    }

    @Test func twoHoursAreEnough() throws {
        let layout = try Self.layout(.sun, stage: Self.stages[0]) { Array($0.prefix(2)) }
        #expect(layout.spots.count == 2)
        #expect(layout.spots[0].point.x == Self.stages[0].first)
        #expect(!layout.line.path.isEmpty)
    }

    @Test func theKeysStopAtBothEnds() throws {
        let layout = try Self.layout(.sun, stage: Self.stages[0])
        #expect(layout.spot(1, from: nil)?.slot == 1)
        #expect(layout.spot(-1, from: 1)?.slot == 0)
        #expect(layout.spot(-6, from: 2)?.slot == 0)
        #expect(layout.spot(6, from: 69)?.slot == 71)
        #expect(layout.spot(at: Self.stages[0].first - 60) == nil)
    }

    @Test func turnedRoundEverythingKeepsItsSize() throws {
        var layout = try Self.layout(.sun, stage: Self.stages[0])
        let frame = layout.hours[1].frame
        layout.isMirrored = true
        let mirrored = layout.frame(frame)
        #expect(mirrored.size == frame.size)
        #expect(abs(mirrored.midX - layout.x(frame.midX)) < 0.001)
        #expect(layout.x(layout.x(100)) == 100)
    }

    @Test func aPolarNightHasNoShade() throws {
        let layout = try Self.layout(.frost, stage: Self.stages[0])
        #expect(!layout.sky.hasNight && layout.sky.shade(12) == 0)
        #expect(layout.sky.isPolarNight)
    }

    /// Warm is above cold on every phone, with room to see by how much.
    @Test(arguments: [DynamicTypeSize.xSmall, .large, .xLarge, .xxLarge, .xxxLarge])
    func theLineIsNeverSquashed(_ type: DynamicTypeSize) {
        for (width, height) in [(693, 320), (568, 320), (667, 375), (560, 480), (620, 520), (600, 600), (874, 402)] {
            let stage = GraphStage(size: CGSize(width: width, height: height), margin: 0, typeSize: type)
            #expect(stage.kind == .stacked || stage.low - stage.top >= 40, "\(stage.low - stage.top) in \(stage.size)")
        }
    }

    @Test(arguments: [
        (CGSize(width: 874, height: 402), GraphStage.Kind.side), (CGSize(width: 1194, height: 834), .wide),
        (CGSize(width: 402, height: 874), .stacked), (CGSize(width: 1440, height: 900), .wide),
    ])
    func theWindowDecides(_ size: CGSize, _ kind: GraphStage.Kind) {
        #expect(GraphStage(size: size, margin: 0, typeSize: .large).kind == kind)
        #expect(GraphStage(size: size, margin: 0, typeSize: .accessibility1).kind == .stacked)
    }

    /// A page that comes up is laid out in every size on its way, from none at all.
    @Test(arguments: [DynamicTypeSize.large, .accessibility3])
    func noSizeIsTooSmallToLayOut(_ type: DynamicTypeSize) throws {
        #expect(!GraphStage(size: .zero, margin: 0, typeSize: type).hasRoom)
        for width in stride(from: 0.0, through: 900, by: 60) {
            for height in stride(from: 0.0, through: 900, by: 60) {
                for margin in [0.0, 62] {
                    let stage = GraphStage(
                        size: CGSize(width: width, height: height), margin: margin, typeSize: type)
                    guard stage.hasRoom else { continue }
                    _ = SkyMarks(try Self.layout(.rain, stage: stage))
                }
            }
        }
    }
}

