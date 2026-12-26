import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// What stands still over the moving hours can be read at every one of them.
struct HourNamesTests {
    typealias Window = HourStageTests.Window

    struct Chart {
        let layout: GraphLayout
        let stage: HourStage
        let place: CGRect
        let names: HourNames

        init(
            _ mood: SampleMood, _ window: Window, language: String = "en_GB", isDark: Bool = false, hours: Int = 0,
            enough: Double = HourNames.enough
        ) throws {
            let town = try #require(GraphLayoutTests.towns[mood.townKey])
            let at = try #require(town.place)
            let zone = try #require(TimeZone(identifier: town.zone))
            let now = mood.moment.addingTimeInterval(Double(hours) * 3600)
            let forecast = Forecast.sample(mood, at: at, date: now, timeZone: zone)
            let format = WeatherFormat(locale: Locale(identifier: language))
            let days = forecast.days?.value ?? []
            let all = try #require(forecast.hours).value
            let meteogram = try #require(Meteogram(
                hours: all, days: days, timeZone: zone, now: now,
                unit: format.temperatureUnit, rainUnit: format.rainUnit))
            stage = window.stage(last: GraphLayout.lastSlot(meteogram))
            layout = try GraphLayoutTests.chart(
                forecast, town: town.name, zone: zone, now: now, language: language, stage: stage.graph,
                isDark: isDark)
            let type = stage.graph.type
            let font = GraphFont(size: type.title, weight: .semibold, tracking: -0.02 * type.title)
            place = CGRect(
                x: stage.margin + 56, y: stage.top + 8, width: font.width(town.name), height: type.titleLine)
            let view = stage.isUpright
                ? stage.foot...window.size.width - stage.margin
                : place.maxX + 24...window.size.width - stage.margin - 100
            names = HourNames(
                layout: layout, stage: stage, meteogram: meteogram, days: days, place: place, view: view,
                format: format, timeZone: zone, today: language.hasPrefix("cs") ? "Dnes" : "Today", enough: enough)
        }

        /// Between a word and the worst place behind it, worked out from the sky itself.
        func contrast(_ ink: HourNames.Ink, _ frame: CGRect, at hour: Int) -> Double {
            let graph = stage.graph
            var worst = Double.infinity
            for x in stride(from: frame.minX, through: frame.maxX, by: 3) {
                let slot = graph.slot(x + CGFloat(hour) * stage.road.step)
                let column = layout.sky.column(min(max(slot, 0), Double(stage.road.last)))
                for y in [frame.minY + 3, frame.midY, frame.maxY - 3] {
                    let fall = HourSky.fall(graph.skyShare(y))
                    var light = column.upper.mixed(column.lower, fall)
                    light = light.covered(by: names.heads[hour].light(fall), stage.veil(y))
                    if let shade = ink.shade {
                        light = light.covered(by: shade.color, shade.share * GraphLayout.Shade.edge)
                    }
                    worst = min(worst, ink.color.contrast(light))
                }
            }
            return worst
        }

        func frame(_ day: HourNames.Day, at hour: Int) -> CGRect {
            CGRect(
                x: day.left(at: CGFloat(hour) * stage.road.step, in: names.view), y: day.label.frame.minY,
                width: day.width, height: day.label.frame.height)
        }
    }

    @Test(arguments: SampleMood.allCases, [false, true])
    func everyWordCanBeReadAtEveryHour(_ mood: SampleMood, isDark: Bool) throws {
        for window in [Window.upright, Window.side, Window.all[3], Window.all[6]] {
            let chart = try Chart(mood, window, isDark: isDark)
            for hour in 0...chart.stage.road.last {
                let place = chart.contrast(chart.names.place[hour], chart.place, at: hour)
                #expect(place >= 4.5, "\(place): the place at \(hour) in \(window)")
                for day in chart.names.days where day.seen?.contains(hour) == true {
                    let name = chart.contrast(day.inks[hour], chart.frame(day, at: hour), at: hour)
                    #expect(name >= 4.5, "\(name): \(day.label.text) at \(hour) in \(window)")
                }
            }
        }
    }

    /// With increased contrast the names get the seven to one that is asked for.
    @Test(arguments: SampleMood.allCases, [false, true])
    func increasedContrastIsReached(_ mood: SampleMood, isDark: Bool) throws {
        for window in [Window.upright, Window.side, Window.all[3], Window.all[6]] {
            let chart = try Chart(mood, window, isDark: isDark, enough: 7)
            for hour in 0...chart.stage.road.last {
                let place = chart.contrast(chart.names.place[hour], chart.place, at: hour)
                #expect(place >= 6.95, "\(place): the place at \(hour) in \(window)")
                for day in chart.names.days where day.seen?.contains(hour) == true {
                    let name = chart.contrast(day.inks[hour], chart.frame(day, at: hour), at: hour)
                    #expect(name >= 6.95, "\(name): \(day.label.text) at \(hour) in \(window)")
                }
            }
        }
    }

    /// Whatever the hour at which the page is opened.
    @Test(arguments: [SampleMood.sun, .rain, .frost], [3, 7, 11, 15, 19, 22])
    func norDoesItMatterWhenThePageIsOpened(_ mood: SampleMood, _ later: Int) throws {
        for window in [Window.upright, Window.side] {
            let chart = try Chart(mood, window, hours: later)
            for hour in 0...chart.stage.road.last {
                #expect(chart.contrast(chart.names.place[hour], chart.place, at: hour) >= 4.5)
                for day in chart.names.days where day.seen?.contains(hour) == true {
                    #expect(chart.contrast(day.inks[hour], chart.frame(day, at: hour), at: hour) >= 4.5)
                }
            }
        }
    }

    @Test(arguments: GraphLayoutTests.Look.all)
    func theDaysNeverMeet(_ look: GraphLayoutTests.Look) throws {
        for window in Window.all {
            let chart = try Chart(look.mood, window, language: look.language)
            #expect(!chart.names.days.isEmpty)
            #expect(chart.names.days.allSatisfy { $0.inks.count == chart.stage.road.last + 1 || $0.seen == nil })
            for hour in 0...chart.stage.road.last {
                let seen = chart.names.days.filter { $0.seen?.contains(hour) == true }
                let frames = seen.map { chart.frame($0, at: hour) }
                for (one, next) in zip(frames, frames.dropFirst()) {
                    #expect(one.maxX + 8 <= next.minX, "\(seen.map(\.label.text)) at \(hour) in \(window)")
                }
                #expect(frames.allSatisfy {
                    $0.minX >= chart.names.view.lowerBound - 0.5 && $0.maxX <= chart.names.view.upperBound + 0.5
                })
            }
        }
    }

    @Test func whiteClocksStandOnDarkSkies() throws {
        let chart = try Chart(.sun, .upright)
        let clocks = chart.names.heads.map(\.isClockWhite)
        #expect(clocks.contains(true) && clocks.contains(false))
        // It does not flicker while the hours roll by.
        #expect(zip(clocks, clocks.dropFirst()).count { $0 != $1 } <= 6)
    }

    // MARK: The hour that is read

    private static let start = Date(timeIntervalSince1970: 1_781_000_000)

    @Test func theSameHourOfTheClockStaysWhenOneHasPassed() {
        var walk = HourWalk(at: 30)
        walk.begin(at: Self.start)
        #expect(walk.hour == 30 && walk.wish == nil)
        walk.begin(at: Self.start.addingTimeInterval(3600))
        #expect(walk.hour == 29 && walk.wish == .stand(at: 29))
    }

    /// All of the forecast expired, so the page was gone until the new one came.
    @MainActor @Test func theHourOutlivesAGapWithoutWeather() {
        let window = WindowState()
        window.hourRest(for: "prague").walk = HourWalk(at: 13)
        window.hourRest(for: "prague").walk.begin(at: Self.start)
        var walk = window.hourRest(for: "prague").walk
        walk.begin(at: Self.start.addingTimeInterval(3600))
        #expect(walk.hour == 12)
        // Another place, and a page that was closed, begin at Now.
        #expect(window.hourRest(for: "oslo").walk.hour == 0)
        let left = window.hourRest(for: "oslo")
        window.forgetHour()
        // It may still roll on while it goes.
        left.walk = HourWalk(at: 20)
        #expect(window.hourRest(for: "oslo").walk.hour == 0)
    }

    @Test func nowStaysNow() {
        var walk = HourWalk()
        walk.begin(at: Self.start)
        walk.begin(at: Self.start.addingTimeInterval(7200))
        #expect(walk.hour == 0 && walk.wish == nil)
    }

    @Test func anHourThatIsOverGivesWayToNow() {
        var walk = HourWalk(at: 2)
        walk.begin(at: Self.start)
        walk.begin(at: Self.start.addingTimeInterval(5 * 3600))
        #expect(walk.hour == 0 && walk.wish == .stand(at: 0))
    }
}
