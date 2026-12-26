import CoreGraphics
import Foundation
import WeatherFrogKit

/// What stands still over the moving hours and is read on their sky: the place, the days, and the one sky behind
/// the clock. Worked out once for every hour the chart can rest on, so that only the hour has to be looked up.
///
/// Like the layout it runs to the right.
struct HourNames: Sendable, Hashable {
    /// The sky behind the clock, the place and "Now", from edge to edge.
    struct Head: Sendable, Hashable {
        let upper, lower: LinearColor
        /// Whether a white clock can be read on it.
        let isClockWhite: Bool

        func light(_ fall: Double) -> LinearColor { upper.mixed(lower, fall) }
    }

    struct Ink: Sendable, Hashable {
        let color: LinearColor
        /// Behind the words, where the sky alone gives neither ink enough contrast.
        var shade: Shade?
    }

    /// A soft patch of the sky's own night under white words, of its day under dark ones.
    struct Shade: Sendable, Hashable {
        let color: LinearColor
        /// In its middle. Its soft edge leaves at least `GraphLayout.Shade.edge` of that behind the words.
        let share: Double
    }

    struct Day: Sendable, Hashable, Identifiable {
        let id: Int
        let label: GraphLayout.Label
        /// The light hours it belongs to, in the content.
        let light: ClosedRange<CGFloat>
        /// Over the middle of the day.
        let middle: CGFloat
        /// The first and the last hour at which it is whole.
        fileprivate(set) var seen: ClosedRange<Int>?
        fileprivate(set) var inks: [Ink] = []

        var width: CGFloat { label.frame.width }

        /// Its left edge in the window when the content has moved that far. It stays in view as long as its light
        /// hours do, and its evening pushes it out.
        func left(at way: CGFloat, in view: ClosedRange<CGFloat>) -> CGFloat {
            let held = min(view.upperBound - width, max(view.lowerBound, middle - width / 2 - way))
            return min(light.upperBound - width - way, max(light.lowerBound - way, held))
        }
    }

    let heads: [Head]
    let place: [Ink]
    let days: [Day]
    /// Between the place's name or the edge of the window and the other one.
    let view: ClosedRange<CGFloat>

    /// What small text needs, and a hair more.
    static let enough = 4.52

    /// - Parameters:
    ///   - place: the words that name the place, in the window.
    ///   - view: where the days can stand in the window.
    ///   - enough: the contrast every word gets.
    init(
        layout: GraphLayout, stage: HourStage, meteogram: Meteogram, days: [DayForecast], place: CGRect,
        view: ClosedRange<CGFloat>, format: WeatherFormat, timeZone: TimeZone, today: String,
        enough: Double = Self.enough
    ) {
        let sky = Columns(layout: layout, stage: stage)
        let hours = 0...stage.road.last
        heads = Self.heads(sky)
        self.view = view
        let reader = InkReader(sky: sky, heads: heads, enough: enough)

        var last: LinearColor?
        self.place = hours.map { hour in
            let ink = reader.ink(place, at: hour, after: last)
            last = ink.color
            return ink
        }

        self.days = Self.names(
            layout: layout, stage: stage, meteogram: meteogram, days: days, format: format, timeZone: timeZone,
            today: today
        ).map { day in
            var day = day
            let resting = hours.filter { hour in
                let left = day.left(at: sky.way(hour), in: view)
                return left >= view.lowerBound - 0.5 && left + day.width <= view.upperBound + 0.5
            }
            guard let first = resting.first, let end = resting.last else { return day }
            day.seen = first...end
            var last: LinearColor?
            let inks = (first...end).map { hour in
                let frame = CGRect(
                    x: day.left(at: sky.way(hour), in: view), y: day.label.frame.minY, width: day.width,
                    height: day.label.frame.height)
                let ink = reader.ink(frame, at: hour, after: last)
                last = ink.color
                return ink
            }
            // Before it comes it already has the ink it comes in.
            day.inks = hours.map { inks[min(max($0, first), end) - first] }
            return day
        }
    }

    // MARK: The sky behind the clock

    /// That of the day or that of the night, whichever has more hours in view. It changes its mind only when the
    /// other one has two hours more. Of those hours the middle one by brightness.
    private static func heads(_ sky: Columns) -> [Head] {
        let stage = sky.stage
        let clock: [CGFloat] = max(stage.window.width, stage.window.height) >= 740 ? [20, 44] : [4, 17]
        let width = stage.road.hourWidth
        var isNight: Bool?
        return (0...stage.road.last).map { hour in
            var seen: [Bool: [(upper: LinearColor, lower: LinearColor)]] = [false: [], true: []]
            for x in stride(from: width / 2, to: stage.window.width, by: width) {
                let slot = sky.slot(x, at: hour)
                seen[sky.isNight(slot), default: []].append(sky.column(slot))
            }
            let (day, night) = (seen[false]?.count ?? 0, seen[true]?.count ?? 0)
            let more = night > day
            if let now = isNight {
                let (own, other) = now ? (night, day) : (day, night)
                if other > own + 2 || own == 0 { isNight = !now }
            } else {
                isNight = more
            }
            let sorted = (seen[isNight ?? more] ?? []).sorted { $0.upper.luminance < $1.upper.luminance }
            let middle = sorted.isEmpty ? sky.column(Double(hour)) : sorted[sorted.count / 2]
            let white = LinearColor(red: 1, green: 1, blue: 1)
            let worst = clock.map { y in
                white.contrast(middle.upper.mixed(middle.lower, sky.fall(y)))
            }.min() ?? 1
            return Head(upper: middle.upper, lower: middle.lower, isClockWhite: worst >= 4.5)
        }
    }

    // MARK: The days

    private static func names(
        layout: GraphLayout, stage: HourStage, meteogram: Meteogram, days: [DayForecast], format: WeatherFormat,
        timeZone: TimeZone, today: String
    ) -> [Day] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let graph = stage.graph
        let lastSlot = Double(stage.road.last)
        func slot(_ date: Date) -> Double { date.timeIntervalSince(meteogram.start) / 3600 }
        func weekday(_ date: Date, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
            var style = Date.FormatStyle(locale: format.locale, calendar: calendar, timeZone: timeZone).weekday(width)
            style.capitalizationContext = .beginningOfSentence
            return date.formatted(style)
        }
        let font = graph.type.nameFont
        let (start, end) = (graph.first - 12, graph.size.width - 16)
        let starts = [calendar.startOfDay(for: meteogram.start)]
            + meteogram.midnights.filter { $0 > meteogram.start && slot($0) <= lastSlot }

        var names: [Day] = []
        for (index, midnight) in starts.enumerated() {
            guard let day = calendar.dateInterval(of: .day, for: midnight) else { continue }
            let (from, to) = (slot(day.start), slot(day.end))
            let sun = days.first { calendar.isDate($0.date, inSameDayAs: midnight) }?.sun
            let isToday = index == 0 && layout.startsNow
            let long = isToday ? today : weekday(midnight, .wide)
            let short = isToday ? today : weekday(midnight, .abbreviated)

            // Without a sunrise or a sunset the light goes on to the end of the day.
            let rise = sun?.sunrise.map { slot($0) + 0.8 }
            let set = sun?.sunset.map { slot($0) - 0.8 }
            var left = (rise ?? from) < 0 ? start : graph.x(rise ?? from) + (rise == nil ? 7 : 0)
            var right = (set ?? to) >= lastSlot ? end : graph.x(set ?? to) - (set == nil ? 7 : 0)
            var text = long
            if right - left < font.width(text) { text = short }
            if right - left < font.width(text) {
                // Too little light is left in this day: all of its hours.
                left = from > 0 ? graph.x(from) + 7 : start
                right = to >= lastSlot ? end : graph.x(to) - 7
                text = right - left < font.width(long) ? short : long
                right = max(right, left + font.width(text))
            }
            if let before = names.last { left = max(left, before.light.upperBound + 14) }
            let width = font.width(text)
            guard right - left >= width - 0.5 else { continue }
            let noon = if let rise, let set { (rise + set) / 2 } else { (from + to) / 2 }
            names.append(Day(
                id: index,
                label: GraphLayout.Label(
                    text: text, font: font,
                    frame: CGRect(x: left, y: graph.names, width: width, height: graph.type.nameLine)),
                light: left...max(right, left + width), middle: graph.x(noon)))
        }
        return names
    }
}

/// The colours of the hours' sky, close enough to each other to be read off instead of being worked out again.
private struct Columns {
    let stage: HourStage
    private let layout: GraphLayout
    private let columns: [(upper: LinearColor, lower: LinearColor)]
    private static let perHour = 4.0

    init(layout: GraphLayout, stage: HourStage) {
        self.layout = layout
        self.stage = stage
        columns = (0...Int(Double(stage.road.last) * Self.perHour)).map { layout.sky.column(Double($0) / Self.perHour) }
    }

    func way(_ hour: Int) -> CGFloat { CGFloat(hour) * stage.road.step }

    /// The hour whose sky is behind a place of the window.
    func slot(_ x: CGFloat, at hour: Int) -> Double {
        min(max(stage.graph.slot(x + way(hour)), 0), Double(stage.road.last))
    }

    func column(_ slot: Double) -> (upper: LinearColor, lower: LinearColor) {
        let place = slot * Self.perHour
        let index = min(max(Int(place), 0), columns.count - 1)
        let next = columns[min(index + 1, columns.count - 1)]
        let share = min(max(place - Double(index), 0), 1)
        return (columns[index].upper.mixed(next.upper, share), columns[index].lower.mixed(next.lower, share))
    }

    func isNight(_ slot: Double) -> Bool { layout.sky.isPolarNight || layout.sky.sun(slot) < 0 }
    func fall(_ y: CGFloat) -> Double { HourSky.fall(stage.graph.skyShare(y)) }
    func shade(underWhite isWhite: Bool, _ y: CGFloat) -> LinearColor {
        layout.sky.shade(underWhite: isWhite, down: stage.graph.skyShare(y))
    }
    var backdrop: Backdrop { layout.sky.backdrop }
    var isDark: Bool { layout.sky.isDark }
}

/// Finds one ink for a whole word at an hour.
private struct InkReader {
    let sky: Columns
    let heads: [HourNames.Head]
    let enough: Double
    private let inks: [LinearColor]
    private static let white = LinearColor(red: 1, green: 1, blue: 1)

    init(sky: Columns, heads: [HourNames.Head], enough: Double) {
        self.sky = sky
        self.heads = heads
        self.enough = enough
        // The mood's own, and the other one of white and dark.
        let own = Palette(sky.backdrop, isDark: sky.isDark).words
        let other = own.luminance > 0.5
            ? Palette(sky.backdrop == .heat ? .heat : .sun, isDark: false).words : Self.white
        // Neither may be enough for increased contrast. Black is, on a light sky.
        inks = [own, other] + (enough > HourNames.enough ? [LinearColor(red: 0, green: 0, blue: 0)] : [])
    }

    /// The ink the word had at the hour before if it can still be read, else the mood's own, else the other one.
    func ink(_ frame: CGRect, at hour: Int, after last: LinearColor?) -> HourNames.Ink {
        let behind = behind(frame, at: hour)
        if let ink = ([last].compactMap(\.self) + inks).first(where: { worst($0, behind) >= enough }) {
            return HourNames.Ink(color: ink)
        }
        let shaded = inks.map { ink in
            let shade = sky.shade(underWhite: ink.luminance > 0.5, frame.midY)
            let share = stride(from: 0.05, to: 1, by: 0.05).first { share in
                worst(ink, behind.map { $0.covered(by: shade, share * GraphLayout.Shade.edge) }) >= enough
            } ?? 1
            return HourNames.Ink(color: ink, shade: HourNames.Shade(color: shade, share: share))
        }
        return shaded.min { ($0.shade?.share ?? 0) < ($1.shade?.share ?? 0) } ?? HourNames.Ink(color: inks[0])
    }

    private func worst(_ ink: LinearColor, _ behind: [LinearColor]) -> Double {
        behind.map(ink.contrast).min() ?? 1
    }

    /// What is seen behind a word: the hours' sky, with the one behind the clock over it.
    private func behind(_ frame: CGRect, at hour: Int) -> [LinearColor] {
        let rows = [frame.minY + 3, frame.midY, frame.maxY - 3].map { y in
            (fall: sky.fall(y), veil: sky.stage.veil(y), head: heads[hour].light(sky.fall(y)))
        }
        return stride(from: frame.minX, through: frame.maxX + 3.9, by: 4).flatMap { x in
            let (upper, lower) = sky.column(sky.slot(min(x, frame.maxX), at: hour))
            return rows.map { row in
                let light = upper.mixed(lower, row.fall)
                return row.veil > 0 ? light.covered(by: row.head, row.veil) : light
            }
        }
    }
}

extension LinearColor {
    /// With another colour laid over it, mixed as the screen mixes: in sRGB and not in light.
    func covered(by other: LinearColor, _ share: Double) -> LinearColor {
        func mix(_ one: Double, _ two: Double) -> Double {
            Self.light(Self.shown(one) * (1 - share) + Self.shown(two) * share)
        }
        return LinearColor(red: mix(red, other.red), green: mix(green, other.green), blue: mix(blue, other.blue))
    }

    private static func shown(_ value: Double) -> Double {
        value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
    }

    private static func light(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
}
