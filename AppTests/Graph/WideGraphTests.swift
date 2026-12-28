import CoreGraphics
import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The chart in the place of a wide window's page.
struct WideGraphTests {
    struct Window: Sendable, CustomTestStringConvertible {
        let width, height: CGFloat
        var isMac = false
        var isOpen = false
        var bar: CGFloat = 0
        var isPushed = false

        var stage: WideStage {
            WideStage(
                size: CGSize(width: width, height: height), hasPlacesOpen: isOpen, isMac: isMac, bar: bar,
                isPushed: isPushed)
        }

        var testDescription: String {
            "\(Int(width)) x \(Int(height))\(isMac ? ", Mac" : "")\(isOpen ? ", places" : "")\(bar > 0 ? ", Duo" : "")"
        }
    }

    /// iPads both ways, windows of a Mac with and without places, down to the lowest, and an iPhone Duo.
    static let windows: [Window] = [
        (1194, 834), (834, 1194), (744, 1133), (1133, 744), (1024, 768), (768, 1024), (1080, 810), (1112, 834),
        (820, 1180), (1210, 834), (1366, 1024), (1024, 1366),
    ].map { Window(width: $0.0, height: $0.1, isOpen: $0.0 >= 1000) } + [
        (980, 760), (1440, 900), (1000, 760), (1301, 760), (1302, 760), (800, 760), (680, 760), (744, 1000),
        (980, 600), (1200, 640), (900, 520), (1000, 480), (680, 480), (1920, 1200), (2560, 1400),
    ].flatMap { size in
        [false, true].filter { !$0 || size.0 >= 1000 }.map {
            Window(width: size.0, height: size.1, isMac: true, isOpen: $0)
        }
    } + [Window(width: 951, height: 669, bar: 84)]

    struct Look: Sendable, CustomTestStringConvertible {
        let mood: SampleMood
        let isDark: Bool
        var testDescription: String { "\(mood)\(isDark ? ", dark" : "")" }
        static let all = SampleMood.allCases.flatMap { mood in [false, true].map { Look(mood: mood, isDark: $0) } }
    }

    /// The chart as the page shows it, far from the device, with the window's sky behind its beginning.
    static func layout(
        _ mood: SampleMood, _ window: Window, language: String = "en_GB", isDark: Bool = false,
        typeSize: DynamicTypeSize = .large, isMirrored: Bool = false
    ) throws -> GraphLayout {
        let town = try #require(GraphLayoutTests.towns[mood.townKey])
        let place = try #require(town.place)
        let zone = try #require(TimeZone(identifier: town.zone))
        let format = WeatherFormat(locale: Locale(identifier: language))
        let forecast = Forecast.sample(mood, at: place, date: mood.moment, timeZone: zone)
        let hours = try #require(forecast.hours).value
        let days = forecast.days?.value ?? []
        let meteogram = try #require(Meteogram(
            hours: hours, days: days, timeZone: zone, now: mood.moment))
        let first = try #require(hours.first)
        let backdrop = Backdrop(
            condition: first.condition, temperature: first.temperature, isDaylight: first.isDaylight)
        let (page, stage) = (window.stage, GraphStage(window.stage, typeSize: typeSize))
        let sky = WindowSky(
            fields: Palette(backdrop, isDark: isDark).sky, light: WideLight(page, isMirrored: isMirrored),
            origin: page.origin + page.push)
        let isCzech = language.hasPrefix("cs")
        var layout = GraphLayout(
            meteogram: meteogram, place: forecast.place, days: days, backdrop: backdrop, isDark: isDark, stage: stage,
            title: town.name, note: isCzech ? "V místním čase" : "Shown in local time",
            window: stage.fade > 0 ? sky : nil, format: format, timeZone: zone, now: mood.moment,
            words: GraphLayout.Words(now: isCzech ? "Teď" : "Now", today: isCzech ? "Dnes" : "Today"))
        layout.isMirrored = isMirrored
        return layout
    }

    // MARK: The measures

    /// What the drawing measures in some of its windows, from the page's edge and the top of the window.
    struct Drawn: Sendable, CustomTestStringConvertible {
        let window: Window
        let name: CGPoint
        let days, first, last: CGFloat
        /// The highest and the lowest place of the sunny line. The lowest is measured in the app: the drawing goes down
        /// to the rounded degree of a single hour, the calmer line only to within half a degree of it.
        let top, low: CGFloat
        /// `bar` is the longest one, of 1.4 millimetres where 1.8 would fill the room.
        let hours, rain, bar, wind, credit: CGFloat
        /// Hours between two labels.
        let step: Int

        var testDescription: String { window.testDescription }
    }

    static let drawn = [
        Drawn(
            window: Window(width: 1194, height: 834, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43, first: 269,
            last: 844, top: 204.4, low: 502.9, hours: 555.8, rain: 582.1, bar: 55.2, wind: 703.5, credit: 768,
            step: 3),
        Drawn(
            window: Window(width: 834, height: 1194), name: CGPoint(x: 32, y: 36), days: 43, first: 255, last: 786,
            top: 380.4, low: 790.8, hours: 855.8, rain: 888.1, bar: 78.6, wind: 1051.5, credit: 1128, step: 6),
        Drawn(
            window: Window(width: 744, height: 1133), name: CGPoint(x: 28, y: 36), days: 43, first: 232, last: 696,
            top: 361.8, low: 741.9, hours: 804.9, rain: 836.1, bar: 74.7, wind: 992.6, credit: 1067, step: 6),
        Drawn(
            window: Window(width: 1133, height: 744, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43, first: 254,
            last: 783, top: 166.8, low: 431.5, hours: 481.3, rain: 506.1, bar: 49, wind: 616.5, credit: 678, step: 6),
        Drawn(
            window: Window(width: 1024, height: 768, isOpen: true), name: CGPoint(x: 28, y: 36), days: 43, first: 232,
            last: 674, top: 191.7, low: 450.7, hours: 501.3, rain: 526.5, bar: 50.6, wind: 639.7, credit: 702,
            step: 6),
        Drawn(
            window: Window(width: 1366, height: 1024, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43, first: 306,
            last: 1016, top: 275.8, low: 654.6, hours: 714, rain: 743.4, bar: 67.7, wind: 887.2, credit: 958, step: 3),
        Drawn(
            window: Window(width: 1024, height: 1366, isOpen: true), name: CGPoint(x: 28, y: 36), days: 43, first: 232,
            last: 674, top: 494.8, low: 928.4, hours: 999, rain: 1034, bar: 90.2, wind: 1218, credit: 1300, step: 6),
        Drawn(
            window: Window(width: 980, height: 760, isMac: true), name: CGPoint(x: 32, y: 58), days: 65, first: 291,
            last: 932, top: 180.9, low: 453.6, hours: 504, rain: 529, bar: 50.6, wind: 642, credit: 704, step: 3),
        Drawn(
            window: Window(width: 1440, height: 900, isMac: true, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43,
            first: 306, last: 1090, top: 211.4, low: 565.1, hours: 620.3, rain: 647.7, bar: 59.9, wind: 777.3,
            credit: 844, step: 3),
        Drawn(
            window: Window(width: 680, height: 760, isMac: true), name: CGPoint(x: 28, y: 58), days: 65, first: 232,
            last: 632, top: 208.4, low: 453.6, hours: 504, rain: 529, bar: 50.6, wind: 642, credit: 704, step: 6),
        Drawn(
            window: Window(width: 1200, height: 640, isMac: true, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43,
            first: 271, last: 850, top: 157.5, low: 351.7, hours: 400, rain: 424, bar: 42, wind: 524, credit: 584,
            step: 3),
        Drawn(
            window: Window(width: 900, height: 520, isMac: true), name: CGPoint(x: 32, y: 58), days: 65, first: 271,
            last: 852, top: 177.2, low: 242.5, hours: 290, rain: 314, bar: 34.2, wind: 404, credit: 464, step: 3),
        Drawn(
            window: Window(width: 1200, height: 640, isMac: true), name: CGPoint(x: 32, y: 58), days: 65, first: 306,
            last: 1152, top: 179.1, low: 351.7, hours: 400, rain: 424, bar: 42, wind: 524, credit: 584, step: 3),
        Drawn(
            window: Window(width: 951, height: 669, bar: 84), name: CGPoint(x: 32, y: 36), days: 43, first: 263,
            last: 819, top: 157.8, low: 367.7, hours: 416, rain: 440, bar: 44.3, wind: 543, credit: 603, step: 6),
        Drawn(
            window: Window(width: 1920, height: 1200, isMac: true, isOpen: true), name: CGPoint(x: 32, y: 36), days: 43,
            first: 306, last: 1570, top: 234.3, low: 804.8, hours: 870.3, rain: 902.7, bar: 79.3, wind: 1067.3,
            credit: 1144, step: 3),
    ]

    @Test(arguments: drawn)
    func everythingStandsAsDrawn(_ drawn: Drawn) throws {
        let layout = try Self.layout(.sun, drawn.window)
        let stage = layout.stage
        #expect(stage.kind == .wide)
        #expect(stage.title == drawn.name)
        #expect(stage.names == drawn.days)
        #expect(stage.first == drawn.first && stage.last == drawn.last)
        let line = layout.line.path.boundingBoxOfPath
        for (name, here, there) in [
            ("top", line.minY, drawn.top), ("low", line.maxY, drawn.low), ("hours", stage.hours, drawn.hours),
            ("rain", stage.rain, drawn.rain), ("wind", stage.wind, drawn.wind), ("credit", stage.credit, drawn.credit),
            ("bar", layout.bars.map(\.height).max() ?? 0, drawn.bar),
        ] {
            #expect(abs(here - there) <= 0.7, "\(name): \(here), drawn \(there)")
        }
        let hours = layout.hours.dropFirst().compactMap { Int($0.text) }
        #expect(hours.count > 4)
        #expect(zip(hours, hours.dropFirst()).allSatisfy { ($1 - $0 + 24) % 24 == drawn.step })
    }

    /// The higher the window, the steeper the line: never more than a third is empty between the names and the
    /// first symbol.
    @Test(arguments: windows.filter { $0.height >= 600 && $0.height > $0.width })
    func anUprightWindowIsNotEmpty(_ window: Window) throws {
        // Those of the drawing. In a calm one the line does not fill its height.
        for mood in [SampleMood.sun, .heat, .rain, .frost, .clearNight, .cloud] {
            let layout = try Self.layout(mood, window)
            let symbol = try #require(layout.symbols.map(\.center.y).min()) - GraphLayout.symbolHeight / 2
            let names = layout.stage.names + layout.stage.type.nameLine
            #expect((symbol - names) / window.height <= 0.34, "\(mood)")
        }
    }

    // MARK: The window decides

    /// Beside open places the page of a window from 1000 to 1301 is narrower than one that has places, or even
    /// than a wide one. It stays the page of its window.
    @Test func thePageAgreesWithItsWindow() {
        for width in stride(from: CGFloat(1000), through: 1400, by: 1) {
            for height in [480, 640, 760, 1366] as [CGFloat] {
                let window = Window(width: width, height: height, isMac: true, isOpen: true).stage
                let stage = GraphStage(window, typeSize: .large)
                #expect(stage.kind == .wide)
                #expect(stage.size == CGSize(width: width - 302, height: height))
            }
        }
    }

    /// The line keeps some height in the lowest window there is.
    @Test(arguments: windows)
    func theLineIsNeverFlat(_ window: Window) {
        for type in [DynamicTypeSize.xSmall, .large, .xxLarge, .xxxLarge] {
            let stage = GraphStage(window.stage, typeSize: type)
            #expect(stage.kind == .wide && stage.lineHeight >= 39, "\(stage.lineHeight) in \(type)")
        }
    }

    @Test(arguments: [DynamicTypeSize.accessibility1, .accessibility3, .accessibility5])
    func theLargestTextsHaveTheReadoutOverTheChart(_ type: DynamicTypeSize) throws {
        for (width, height) in [(1000, 760), (1194, 834), (1366, 1024), (1024, 1366)] as [(CGFloat, CGFloat)] {
            var window = Window(width: width, height: height).stage
            window.hasLargeText = true
            let stage = GraphStage(window, typeSize: type)
            #expect(stage.kind == .stacked && stage.frogWidth == 0 && stage.fade == 0)
            #expect(stage.size.width == width && stage.lineHeight >= 100)
            let layout = try GraphLayoutTests.layout(.sun, stage: stage)
            GraphLayoutTests().check(layout, stage)
            // Labels every twelve hours, no row of wind, and the warmest and the coldest hour of each day alone.
            let hours = layout.hours.dropFirst().compactMap { Int($0.text) }
            #expect(zip(hours, hours.dropFirst()).allSatisfy { ($1 - $0 + 24) % 24 == 12 })
            #expect(layout.winds.isEmpty)
            #expect(layout.figures.count <= 8)
        }
    }

    @Test func theSystemsBarTakesNothingAway() throws {
        let window = Window(width: 951, height: 669, bar: 84)
        let layout = try Self.layout(.rain, window)
        // The sky goes on under it, the words do not.
        #expect(layout.stage.size.width == 951)
        let end = 951 - 84 - layout.stage.margin
        #expect(layout.hours.allSatisfy { $0.frame.maxX <= end } && layout.sums.allSatisfy { $0.frame.maxX <= end })
        #expect(layout.winds.allSatisfy { $0.label.frame.maxX <= end })
    }

    // MARK: The words

    @Test(arguments: windows)
    func nothingLiesOnAnythingElse(_ window: Window) throws {
        let tools = window.stage.page - window.stage.capsuleMargin - window.stage.capsuleWidth(1)
        for mood in SampleMood.allCases {
            for language in ["en_GB", "cs_CZ", "en_US"] {
                for type in [DynamicTypeSize.large, .xxxLarge] {
                    let layout = try Self.layout(mood, window, language: language, typeSize: type)
                    GraphLayoutTests().check(layout, layout.stage)
                    let note = try #require(layout.note).label.frame
                    #expect(note.minY == layout.title.label.frame.maxY + 2 && note.minX == layout.stage.margin)
                    for piece in GraphLayoutTests().pieces(layout) {
                        #expect(!piece.frame.intersects(note), "\(piece) on the note, \(mood), \(language), \(type)")
                    }
                    #expect(layout.days.allSatisfy { $0.label.frame.maxX <= tools - 12 }, "\(mood), \(language)")
                }
            }
        }
    }

    /// Also where the window's own sky is seen through the beginning of the chart's.
    @Test(arguments: Look.all)
    func everyNameCanBeRead(_ look: Look) throws {
        for window in Self.windows {
            for isMirrored in [false, true] {
                let layout = try Self.layout(look.mood, window, isDark: look.isDark, isMirrored: isMirrored)
                let page = window.stage
                let sky = WindowSky(
                    fields: Palette(layout.sky.backdrop, isDark: look.isDark).sky,
                    light: WideLight(page, isMirrored: isMirrored), origin: page.origin)
                let inks = SkyInk(sky: layout.sky, stage: layout.stage, window: window.isOpen ? sky : nil)
                for name in [layout.title, layout.note].compactMap(\.self) + layout.days {
                    let contrast = inks.contrast(name.ink, name.label.frame, on: name.shade)
                    #expect(contrast >= SkyInk.enough, "\(contrast): \(name.label.text) in \(window)")
                }
                #expect(layout.note?.ink == layout.title.ink)
            }
        }
    }

    /// Neither drops nor stars nor the relief of a cloud.
    @Test(arguments: [SampleMood.rain, .frost, .clearNight], [windows[0], windows[2], windows[windows.count - 1]])
    func nothingStandsBehindTheNames(_ mood: SampleMood, _ window: Window) throws {
        let layout = try Self.layout(mood, window)
        let marks = SkyMarks(layout)
        let picture = try #require(marks.picture.paint())
        let pixels = try Pixels(picture)
        #expect(pixels.most(in: CGRect(origin: .zero, size: layout.stage.size), scale: marks.scale) > 60)
        for name in [layout.title, layout.note].compactMap(\.self) + layout.days {
            #expect(pixels.most(in: name.label.frame, scale: marks.scale) <= 1, "\(name.label.text)")
        }
    }

    /// The thickness of a picture.
    private struct Pixels {
        let bytes: [UInt8]
        let width, height: Int

        init(_ picture: CGImage) throws {
            (width, height) = (picture.width, picture.height)
            var bytes = [UInt8](repeating: 0, count: width * height)
            let context = try #require(CGContext(
                data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue))
            context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
            context.flush()
            self.bytes = bytes
        }

        func most(in frame: CGRect, scale: CGFloat) -> UInt8 {
            let rows = max(0, Int(frame.minY * scale))..<min(height, Int(frame.maxY * scale))
            let columns = max(0, Int(frame.minX * scale))..<min(width, Int(frame.maxX * scale))
            return rows.map { row in columns.map { bytes[row * width + $0] }.max() ?? 0 }.max() ?? 0
        }
    }

    // MARK: Every figure is true

    /// The line is smoothed and can turn beside the hour that has the value. The figure stands at that hour.
    @Test(arguments: SampleMood.allCases)
    func everyFigureStandsAtItsOwnHour(_ mood: SampleMood) throws {
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: GraphLayoutTests.towns[mood.townKey]?.zone ?? ""))
        for window in Self.windows {
            let layout = try Self.layout(mood, window)
            #expect(!layout.figures.isEmpty)
            for figure in layout.figures {
                let slot = Int(layout.stage.slot(figure.frame.midX - 2).rounded())
                let spot = try #require(layout.spots.first { $0.slot == slot })
                let own = format.temperature(spot.hour.temperature)
                #expect(own == figure.text, "\(figure.text) at \(slot) h, \(window)")
            }
            // Every whole day says its warmest and its coldest hour, unless another figure stands there.
            let days = Dictionary(grouping: layout.spots) { calendar.startOfDay(for: $0.hour.date) }
            for spots in days.values where spots.count == 24 {
                let values = spots.map(\.hour.temperature)
                for value in [values.max(), values.min()].compactMap(\.self) {
                    let places = spots.filter { $0.hour.temperature == value }.map { $0.point.x + 2 }
                    #expect(
                        layout.figures.contains { figure in
                            places.contains { abs($0 - figure.frame.midX) <= (figure.frame.width + 40) / 2 + 6 }
                        }, "\(value) in \(window)")
                }
            }
        }
    }

    /// In the widest windows two hours are a long way, and beside a steep side it goes far down.
    @Test(arguments: [SampleMood.rain, .frost, .sun, .fog], [1366, 1700, 1920, 2560] as [CGFloat])
    func everyFigureStandsCloseToItsLineAndOnce(_ mood: SampleMood, _ width: CGFloat) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: GraphLayoutTests.towns[mood.townKey]?.zone ?? ""))
        let layout = try Self.layout(mood, Window(width: width, height: 1050, isMac: true))
        for figure in layout.figures {
            let foot = layout.line.lowest(figure.frame.minX...figure.frame.maxX)
            #expect(figure.frame.minY - foot <= 14.5, "\(figure.text) \(figure.frame.minY - foot) under the line")
        }
        for (one, next) in zip(layout.figures, layout.figures.dropFirst()) where one.text == next.text {
            let between = layout.spots.filter { (one.frame.midX - 3...next.frame.midX + 3).contains($0.point.x) }
            let values = between.map(\.hour.temperature)
            // The night parts two days, each with its own.
            let days = Set(between.map { calendar.startOfDay(for: $0.hour.date) })
            #expect(
                days.count > 1 || (values.max() ?? 0) - (values.min() ?? 0) > 1,
                "\(one.text) twice")
        }
    }

    /// Also in the afternoon, when no name fits between now and the night. It may begin a little before its day.
    @Test(arguments: windows)
    func theRunningDayKeepsItsName(_ window: Window) throws {
        for look in Look.all where [.heat, .cloud].contains(look.mood) {
            let layout = try Self.layout(look.mood, window, isDark: look.isDark)
            guard layout.stage.kind == .wide else { continue }
            let today = try #require(layout.days.first)
            #expect(today.label.text == "Today", "\(look)")
            #expect(today.label.frame.minX >= layout.stage.first - 24.5, "\(look)")
            #expect(today.label.frame.minX >= layout.title.label.frame.maxX + 12, "\(look)")
        }
    }

    // MARK: Read aloud

    @Test func allThatIsWrittenAboutAnHourIsSpoken() throws {
        let layout = try Self.layout(.cloud, Window(width: 1194, height: 834))
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        func reading(_ spot: GraphLayout.Spot, isFirst: Bool) throws -> GraphReading {
            GraphReading(
                spot.hour, isFirst: isFirst, current: nil, layout: layout, outlook: "Dry for the next 7 days",
                timeZone: try #require(TimeZone(identifier: "Europe/Prague")), format: format)
        }
        let first = try #require(layout.spots.first)
        let from = try #require(WindFrom(first.hour.wind)).text(locale: format.locale)
        let gust = format.spokenWindSpeed(try #require(first.hour.wind.gust))
        #expect(try reading(first, isFirst: true).spokenRest == [from, "Gusts \(gust)", "Dry for the next 7 days"])
        #expect(try reading(#require(layout.spots.last), isFirst: false).spokenRest.count == 2)
    }

    // MARK: Beside the places

    @Test func besidePlacesTheSkyComesOutOfTheWindows() {
        for (isOpen, isPushed) in [(true, false), (false, true)] {
            let window = Window(width: isOpen ? 1194 : 834, height: 834, isOpen: isOpen, isPushed: isPushed)
            let stage = GraphStage(window.stage, typeSize: .large)
            #expect([-10, 0, 45, 90, 500].map { stage.skyThickness($0) } == [0, 0, 0.5, 1, 1])
        }
        let closed = GraphStage(Window(width: 1194, height: 834, isMac: true).stage, typeSize: .large)
        #expect(closed.skyThickness(0) == 1)
    }

    /// The chart runs to the right in its own measure, also where it is turned round on the screen.
    @Test func theWindowsSkyIsTurnedRoundWithIt() {
        let page = Window(width: 1194, height: 834, isOpen: true).stage
        let fields = Palette(.sun, isDark: false).sky
        let light = WideLight(page, isMirrored: false)
        let sky = WindowSky(fields: fields, light: light, origin: page.origin)
        let place = light.place(x: 302 + 40, y: 50)
        #expect(sky.light(x: 40, y: 50) == SkyField.light(of: fields, x: place.x, y: place.y))
        let turned = WideLight(page, isMirrored: true)
        let other = turned.place(x: 1194 - 302 - 40, y: 50)
        #expect(
            WindowSky(fields: fields, light: turned, origin: page.origin).light(x: 40, y: 50)
                == SkyField.light(of: fields, x: other.x, y: other.y))
    }
}
