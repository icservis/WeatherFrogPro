import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The chart whose hours are moved, in every window as small as a phone.
struct HourStageTests {
    struct Window: Sendable, CustomTestStringConvertible {
        let size: CGSize
        let safe: HourStage.Safe

        var testDescription: String { "\(Int(size.width)) x \(Int(size.height))" }
        func stage(
            _ type: DynamicTypeSize = .large, last: Int = 71, hasNote: Bool = false, hasLabel: Bool = true,
            isDry: Bool = false
        ) -> HourStage {
            HourStage(
                window: size, safe: safe, typeSize: type, last: last, hasNote: hasNote, hasLabel: hasLabel,
                isDry: isDry)
        }

        private init(
            _ width: CGFloat, _ height: CGFloat, top: CGFloat = 0, bottom: CGFloat = 0, side: CGFloat = 0,
            sides: PageSides? = nil
        ) {
            size = CGSize(width: width, height: height)
            safe = HourStage.Safe(
                top: top, bottom: bottom, sides: sides ?? PageSides(leading: side, trailing: side))
        }

        static let upright = Window(402, 874, top: 62, bottom: 34)
        static let side = Window(874, 402, bottom: 21, side: 62)
        static let all = [
            upright, Window(440, 956, top: 62, bottom: 34), Window(375, 667, top: 20), Window(320, 568, top: 20),
            side, Window(956, 440, bottom: 21, side: 62), Window(667, 375),
            // The lowest ones: an old phone, and a new one with its display zoomed.
            Window(568, 320), Window(693, 320, bottom: 21, side: 48),
        ] + duo
        /// A closed iPhone Duo with its camera and clock at one side, also on its side and from right to left.
        static let duo = [PageSides(trailing: 84), PageSides(leading: 84)].flatMap { sides in
            [Window(466, 678, bottom: 21, sides: sides), Window(678, 466, bottom: 21, sides: sides)]
        }
    }

    /// The rows of the drawing: the days, the line, the hours, the rain, the wind, the readout and the credit. Upright
    /// the frog stands between the wind and the readout.
    @Test(arguments: zip(Window.all.prefix(7), [
        [128, 250, 422, 474, 496, 568, 651, 802], [128, 250, 504, 556, 578, 650, 733, 884],
        [90, 184, 287, 333, 355, 417, 484, 623], [82, 160, 245, 285, 307, 353, 407, 524],
        [25, 100, 196, 250, 272, 331, 228, 349], [25, 100, 234, 288, 310, 369, 266, 387],
        [25, 100, 169, 223, 245, 304, 201, 322],
    ]))
    func theRowsAreThoseOfTheDrawing(_ window: Window, _ rows: [CGFloat]) {
        let stage = window.stage()
        let graph = stage.graph
        let own = [
            graph.names, graph.top, graph.low, graph.hours, graph.rain, graph.wind, stage.readout.y, graph.credit,
        ]
        for (own, drawn) in zip(own, rows) { #expect(abs(own - drawn) <= 1, "\(own), drawn \(drawn)") }
    }

    /// With larger text, a note and without the label the rows keep their order, and the line some height.
    @Test(arguments: Window.all, [DynamicTypeSize.xSmall, .large, .xLarge, .xxLarge, .xxxLarge])
    func theRowsKeepTheirOrder(_ window: Window, _ type: DynamicTypeSize) {
        let looks = [(false, false), (true, false), (false, true), (true, true)].flatMap { look in
            [false, true].map { (look.0, look.1, $0) }
        }
        for (hasNote, hasLabel, isDry) in looks {
            let stage = window.stage(type, hasNote: hasNote, hasLabel: hasLabel, isDry: isDry)
            guard !stage.isStacked else { continue }
            let graph = stage.graph
            #expect(graph.low - graph.top >= 40)
            #expect(graph.names + graph.type.nameLine <= graph.top)
            #expect(graph.low < graph.hours && graph.hours + graph.type.smallLine <= graph.rain + 1)
            #expect(graph.rain + graph.rainRoom <= graph.wind)
            #expect(graph.wind + graph.type.smallLine <= (stage.isUpright ? stage.readout.y : graph.credit + 9))
            #expect(graph.credit + stage.creditHeight <= window.size.height + 1)
        }
    }

    @Test(arguments: Window.all, [DynamicTypeSize.accessibility1, .accessibility5])
    func theLargestTextsStandAboveTheChart(_ window: Window, _ type: DynamicTypeSize) {
        #expect(window.stage(type).isStacked)
    }

    /// Rain and wind share a line only where both fit; the longest there are may get a hair smaller.
    @Test(arguments: Window.all, [DynamicTypeSize.large, .xLarge, .xxLarge, .xxxLarge])
    func rainAndWindHaveRoom(_ window: Window, _ type: DynamicTypeSize) {
        for hasLabel in [false, true] {
            let stage = window.stage(type, hasLabel: hasLabel)
            guard !stage.isStacked, stage.readout.isWindBeside else { continue }
            let size = stage.graph.type.body
            func width(_ name: String, _ value: String) -> CGFloat {
                GraphFont(size: size, weight: .regular, tracking: -0.01 * size).width(name) + 6
                    + GraphFont(size: size, weight: .semibold, tracking: -0.01 * size).width(value)
            }
            let need = width("Srážky", "10,1 mm, 100\u{a0}%") + 12 + width("Vítr", "12 m/s SZ")
            #expect(need * 0.95 <= window.size.width - stage.foot.width, "\(need) in \(type)")
        }
    }

    /// Beside the list the page goes on beyond the window. Its words end where the page ends for the eye.
    @Test func besideTheListWordsEndBeforeTheCamera() {
        for bar in [0, 84] as [CGFloat] {
            let list = WideStage(
                size: CGSize(width: 678, height: 466), hasPlacesOpen: false, isMac: false, bar: bar, isPushed: true)
            let stage = HourStage(
                window: list.size, safe: HourStage.Safe(sides: PageSides(trailing: bar)), typeSize: .large, last: 71,
                sight: list.sight)
            // From the page's edge to the window's, less the camera.
            #expect(list.size.width - stage.glass.trailing == list.size.width - list.push - bar - 5)
            #expect(stage.glass.leading == 5)
        }
    }

    /// On its side the bars come in only behind the words that say the rain.
    @Test(arguments: Window.all, [DynamicTypeSize.large, .xxxLarge])
    func theBarsKeepClearOfTheReadout(_ window: Window, _ type: DynamicTypeSize) {
        let stage = window.stage(type)
        guard stage.graph.kind == .side else { return }
        #expect(stage.readout.rainEnd <= stage.rowsBegin.lowerBound)
        #expect(stage.rowsBegin.upperBound < stage.graph.first)
        #expect(stage.readout.end <= stage.graph.first - 13)
    }

    // MARK: The beginning and the end

    /// The frog on the readout's sheet covers no row, and the hours stand at the edge of the window.
    @Test(arguments: Window.all, [DynamicTypeSize.xSmall, .large, .xxxLarge])
    func theFrogOnTheReadoutCoversNothing(_ window: Window, _ type: DynamicTypeSize) throws {
        let stage = window.stage(type)
        guard stage.isUpright else {
            #expect(stage.shelf == nil)
            return
        }
        let shelf = try #require(stage.shelf)
        #expect(stage.graph.wind + stage.graph.type.smallLine <= stage.frog.minY)
        #expect(stage.frog.minY < shelf && shelf < stage.readout.y)
        #expect(stage.frog.minX >= 0 && stage.frog.maxX <= window.size.width - window.safe.sides.trailing)
        #expect(stage.graph.first < 48 + window.safe.sides.leading && stage.graph.frogWidth == 0)
        #expect(stage.road.step >= HourRoad.leastStep)
    }

    /// Words, buttons and the frog keep to the page beside the column, the hours go on under it.
    @Test(arguments: Window.duo, [DynamicTypeSize.large, .xxxLarge, .accessibility3])
    func theColumnOfAClosedDuoStaysFree(_ window: Window, _ type: DynamicTypeSize) {
        let (stage, sides, width) = (window.stage(type), window.safe.sides, window.size.width)
        #expect(stage.margin.leading >= sides.leading && stage.margin.trailing >= sides.trailing)
        #expect(stage.foot.leading >= sides.leading && stage.foot.trailing >= sides.trailing)
        // On the side without it they stand as on any other phone.
        #expect(min(stage.margin.leading, stage.margin.trailing) <= 20)
        // The last hour comes out from under it.
        #expect(stage.road.x(of: CGFloat(stage.road.last)) - stage.road.range <= width - sides.trailing - 13)
        // Upright the signs of the weather pass there. On its side the readout stands in between.
        #expect(stage.isBesideClock == (stage.graph.kind != .side))
        #expect(!Window.upright.stage(type).isBesideClock && !Window.side.stage(type).isBesideClock)
        guard !stage.isStacked else { return }
        let readout = stage.readout
        #expect(readout.words >= sides.leading + 20 || readout.words == sides.leading)
        #expect(readout.end <= width - sides.trailing && readout.rainEnd <= width - sides.trailing)
        #expect(stage.glass.trailing > sides.trailing - 7 && stage.glass.leading > sides.leading - 7)
    }

    /// Where a page tells that its frog is, from his picture's frame, is the edge he holds here.
    @Test(arguments: Window.all, [DynamicTypeSize.xSmall, .large, .xxxLarge])
    func theFrogHoldsTheEdgeOfTheReadout(_ window: Window, _ type: DynamicTypeSize) throws {
        for isDry in [false, true] {
            let stage = window.stage(type, isDry: isDry)
            guard let shelf = stage.shelf else { continue }
            let rim = stage.frog.minY + stage.frog.height * Stage.frogChin / Stage.frogPicture.height
            #expect(abs(rim - shelf) < 0.01)
        }
    }

    /// The line of the reading goes behind the readout's sheet, but it never stands on his head.
    @Test(arguments: Window.all) func theReadingEndsAboveTheFrog(_ window: Window) {
        let stage = window.stage()
        guard let shelf = stage.shelf else { return }
        let head = stage.frog.midX - 0.25 * stage.frog.width...stage.frog.midX + 0.25 * stage.frog.width
        let ends = stride(from: CGFloat(0), through: window.size.width, by: 1)
            .map { (x: $0, y: stage.readingEnd(at: $0)) }
        #expect(ends.allSatisfy { !head.contains($0.x) || $0.y < stage.frog.minY })
        #expect(ends.allSatisfy { abs($0.x - stage.frog.midX) < 0.4 * stage.frog.width || $0.y > shelf })
        #expect(ends.allSatisfy { $0.y > stage.graph.wind })
        #expect(zip(ends, ends.dropFirst()).allSatisfy { abs($0.y - $1.y) < 10 })
    }

    /// Without rain its row is gone, and the line has the room.
    @Test(arguments: SampleMood.allCases) func nothingLiesOnAnythingElseOnDryDays(_ mood: SampleMood) throws {
        for window in Window.all {
            for type in [DynamicTypeSize.large, .xxxLarge] {
                let isDry = try GraphLayoutTests.layout(mood, stage: window.stage(type).graph).bars.isEmpty
                let stage = window.stage(type, isDry: isDry)
                check(try GraphLayoutTests.layout(mood, stage: stage.graph), stage)
            }
        }
    }

    /// The row of the rain says at every labelled hour that there is none, upright only, and nothing on a dry forecast.
    @Test(arguments: SampleMood.allCases) func theRowOfTheRainIsARow(_ mood: SampleMood) throws {
        for window in Window.all {
            let stage = window.stage()
            let layout = try GraphLayoutTests.layout(mood, stage: stage.graph)
            guard stage.isUpright, !layout.bars.isEmpty else {
                #expect(layout.dryHours.isEmpty)
                continue
            }
            let bars = layout.bars.filter { bar in
                layout.hours.dropFirst().contains { abs($0.frame.midX - bar.midX) < 1 } || bar.midX == stage.graph.first
            }
            #expect(layout.dryHours.count + bars.count == layout.hours.count)
            for hour in layout.dryHours {
                let dot = CGRect(x: hour.x - 2, y: hour.y, width: 4, height: 4)
                #expect(!layout.bars.contains { $0.intersects(dot) })
                #expect(!layout.sums.contains { $0.frame.intersects(dot) })
            }
        }
    }

    /// Sheet, line and shade go on level for a whole window beyond both ends, without a corner.
    @Test(arguments: SampleMood.allCases) func theSheetHasNoEnd(_ mood: SampleMood) throws {
        for window in Window.all {
            let stage = window.stage()
            let layout = try GraphLayoutTests.layout(mood, stage: stage.graph)
            let graph = stage.graph
            #expect(graph.reach >= window.size.width)
            let sheet = layout.line.sheet(graph.size, reach: graph.reach)
            let (first, last) = (try #require(layout.spots.first).point.y, try #require(layout.spots.last).point.y)
            #expect(sheet.boundingBox.minX == graph.whole.minX && sheet.boundingBox.maxX == graph.whole.maxX)
            #expect(sheet.contains(CGPoint(x: graph.whole.minX + 1, y: first + 1)))
            #expect(!sheet.contains(CGPoint(x: graph.whole.minX + 1, y: first - 1)))
            #expect(sheet.contains(CGPoint(x: graph.whole.maxX - 1, y: last + 1)))
            #expect(!sheet.contains(CGPoint(x: graph.whole.maxX - 1, y: last - 1)))
        }
    }

    /// Behind the last hour the shade lies under the dark sky, as before it, for as far as a finger can pull.
    @Test(arguments: SampleMood.allCases) func afterTheLastHourNightsGoOn(_ mood: SampleMood) throws {
        let graph = Window.upright.stage().graph
        let sky = try GraphLayoutTests.layout(mood, stage: graph).sky
        let slots = stride(from: 72.0, through: graph.slot(graph.whole.maxX), by: 0.25)
        #expect(graph.slot(graph.whole.maxX) > 96)
        #expect(slots.contains { sky.shade($0) > 0.9 } == sky.hasNight)
        for slot in slots where sky.hasNight && abs(sky.sun(slot)) > 0.12 {
            #expect((sky.shade(slot) > 0.5) == (sky.sun(slot) < 0), "\(slot) in \(mood)")
        }
    }

    // MARK: What stands on it

    /// Nothing lies on anything else, and nothing goes beyond the content.
    func check(_ layout: GraphLayout, _ stage: HourStage) {
        let pieces = GraphLayoutTests().pieces(layout).filter { $0.name != "title" }
        let graph = stage.graph
        for (index, one) in pieces.enumerated() {
            #expect(one.frame.minX >= 0 && one.frame.maxX <= stage.road.content, "\(one) in \(stage.window)")
            for other in pieces.dropFirst(index + 1) {
                #expect(
                    !one.frame.insetBy(dx: 0.5, dy: 1.5).intersects(other.frame.insetBy(dx: 0.5, dy: 1.5)),
                    "\(one) on \(other) in \(stage.window), \(graph.type)")
            }
        }
        for sum in layout.sums {
            #expect(layout.bars.allSatisfy { !$0.intersects(sum.frame) }, "\(sum.text) on its rain")
            #expect(sum.frame.maxY <= graph.wind + 1, "\(sum.text) on the wind in \(graph.type)")
        }
        for figure in layout.figures {
            let edge = layout.line.lowest(figure.frame.minX...figure.frame.maxX)
            #expect(figure.frame.minY + 1 >= edge, "\(figure.text) on the line")
        }
        for symbol in layout.symbols {
            let edges = stride(from: symbol.center.x - 11, through: symbol.center.x + 11, by: 1).map(layout.line.y(at:))
            #expect(edges.allSatisfy { symbol.center.y + 9 < $0 }, "symbol \(symbol.slot) on the line")
        }
    }

    @Test(arguments: GraphLayoutTests.Look.all)
    func nothingLiesOnAnythingElse(_ look: GraphLayoutTests.Look) throws {
        for window in Window.all {
            for type in [DynamicTypeSize.large, .xxxLarge, .accessibility3] {
                let stage = window.stage(type)
                check(try GraphLayoutTests.layout(look.mood, language: look.language, stage: stage.graph), stage)
            }
        }
    }

    @Test(arguments: [(-40.0, 50.0), (-40, -39), (0, 0), (-10, 30)])
    func everyRangeOfTemperaturesFits(_ from: Double, _ to: Double) throws {
        for window in Window.all {
            let stage = window.stage()
            check(try GraphLayoutTests.layout(.sun, stage: stage.graph) { hours in
                let all = hours.prefix(72).map(\.temperature)
                let (low, high) = (all.min() ?? 0, all.max() ?? 1)
                return hours.map { hour in
                    hour.with(temperature: (from + (hour.temperature - low) / (high - low) * (to - from)).rounded())
                }
            }, stage)
        }
    }

    /// One day of 40 degrees and one of 20 less, from one hour to the next.
    @Test func aSuddenColdFits() throws {
        for window in Window.all {
            let stage = window.stage()
            check(try GraphLayoutTests.layout(.heat, stage: stage.graph) { hours in
                hours.enumerated().map { $1.with(temperature: $1.temperature - ($0 >= 30 ? 20 : 0)) }
            }, stage)
        }
    }

    @Test(arguments: [
        ("Europe/Prague", "2026-03-28T08:20:00Z"), ("Europe/Prague", "2026-10-24T08:20:00Z"),
        ("America/New_York", "2026-03-07T13:20:00Z"), ("America/New_York", "2026-10-31T13:20:00Z"),
        // Half an hour and three quarters beside the others.
        ("Asia/Kolkata", "2026-06-12T08:20:00Z"), ("Asia/Kathmandu", "2026-06-12T08:20:00Z"),
    ])
    func everyClockFits(_ name: String, _ moment: String) throws {
        let zone = try #require(TimeZone(identifier: name))
        let place = try #require(Coordinate(latitude: 50.0755, longitude: 14.4378))
        let now = try Date(moment, strategy: .iso8601)
        let forecast = Forecast.sample(.rain, at: place, date: now, timeZone: zone)
        for window in Window.all {
            for language in ["en_GB", "en_US"] {
                let stage = window.stage()
                let layout = try GraphLayoutTests.chart(
                    forecast, zone: zone, now: now, language: language, stage: stage.graph)
                check(layout, stage)
                #expect(layout.spots.map(\.slot) == Array(0..<72))
            }
        }
    }

    /// The hours that are moved end where the forecast ends.
    @Test(arguments: [2, 5, 30, 72]) func fewHoursEndSooner(_ count: Int) throws {
        for window in Window.all {
            let stage = window.stage(last: count - 1)
            let layout = try GraphLayoutTests.layout(.rain, stage: stage.graph) { Array($0.prefix(count)) }
            #expect(layout.spots.last?.slot == stage.road.last)
            #expect(layout.spots.allSatisfy { $0.point.x <= stage.road.content })
            #expect(stage.graph.size.width == stage.road.content)
            #expect(stage.road.range >= CGFloat(count - 1) * HourRoad.leastStep - 0.01)
        }
    }

    @Test func aPhoneComesUpFromNoSize() {
        for width in stride(from: 100.0, through: 900, by: 40) {
            for height in stride(from: 100.0, through: 900, by: 40) {
                let stage = HourStage(
                    window: CGSize(width: width, height: height), safe: .init(), typeSize: .large, last: 71)
                #expect(stage.graph.low > stage.graph.top && stage.road.step > 0)
            }
        }
    }
}
