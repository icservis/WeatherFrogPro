import CoreGraphics
import Foundation
import WeatherFrogKit

/// Where everything of the hours in a wide window stands, in points from the upper left corner of the strip. All 72
/// hours are on it, whole ones fill the page, and the words of the day stand under the hours they speak of.
struct WideHours: Sendable, Hashable {
    struct Label: Sendable, Hashable, Identifiable {
        enum Kind: Sendable, Hashable { case now, hour, sunrise, sunset }

        let kind: Kind
        let text: String
        /// The middle.
        let x: CGFloat

        var id: CGFloat { x }
    }

    /// Hours of rain in a row, with their sum.
    struct Spell: Sendable, Hashable, Identifiable {
        let amount, chance: String
        /// The left end of the words, and where the longest column ends.
        let x: CGFloat
        let foot: CGFloat

        var id: CGFloat { x }
    }

    /// A part of a day, or the name of one.
    struct Word: Sendable, Hashable, Identifiable {
        let name: String
        let temperature: String?
        /// The left end.
        let x: CGFloat

        var id: CGFloat { x }
    }

    struct Symbol: Sendable, Hashable, Identifiable {
        let index: Int
        let name: String

        var id: Int { index }
    }

    /// The strip with rain in sight or without. The line gives way to the row of the rain, and the whole keeps
    /// its height.
    struct Level: Sendable, Hashable {
        let run: HourRun
        /// The hours with their temperature under the line.
        let figures: Set<Int>
        /// The top of the words under the hours.
        let words: CGFloat
    }

    let dry, wet: Level
    let symbols: [Symbol]
    let labels: [Label]
    let spells: [Spell]
    let words: [Word]
    let nights: [ClosedRange<CGFloat>]
    let width, height: CGFloat
    /// How many hours are in sight.
    let sight: Int
    private let wetHours: Set<Int>

    /// Of the longest rain column.
    static let rainRoom: CGFloat = 28
    /// Before the upper end of the line, where the symbols and the frog's hands are.
    private static let air: CGFloat = 38
    /// The sun's sign and time keep a figure and an hour away.
    private static let sunRoom: CGFloat = 28
    static let trailing: CGFloat = 44

    /// The height of the strip under its upper end.
    ///
    /// - Parameter line: the room the line has while there is no rain in sight, less 7.
    static func height(line: CGFloat, text: CGFloat) -> CGFloat {
        air + line + 20 + (16 + 22 + 16 + 20) * text
    }

    /// - Parameters:
    ///   - measured: the same hours with what is measured in the running one. The parts of a day are of the forecast.
    ///   - page: the width in sight.
    ///   - line: as in `height(line:text:)`.
    ///   - bundle: with the names of the parts of a day.
    init(
        hours: [HourForecast], measured: [HourForecast], days: [DayForecast], timeZone: TimeZone, now: Date,
        page: CGFloat, margin: CGFloat, line: CGFloat, type: WideType, format: WeatherFormat, bundle: Bundle = .main
    ) {
        let text = type.scale
        let lead = margin + 16
        let across = page - lead - 26
        let grid = HourRun.Grid(
            column: across / max(24, (across / 32).rounded(.down)), lead: lead, trailing: Self.trailing)
        sight = Int((page - 40) / grid.column)

        func run(isWet: Bool) -> HourRun {
            HourRun(
                hours: measured, timeZone: timeZone, now: now, textScale: text, grid: grid,
                figure: { format.temperature($0.temperature) },
                levels: { _ in
                    let height = isWet ? line - 38 : line - 9 + 16 * text
                    let labels = Self.air + height + 21 + 22 * text
                    return HourRun.Levels(
                        top: Self.air, height: height, labels: labels, rain: labels + 4 + 16 * text,
                        rainRoom: Self.rainRoom)
                })
        }
        let dryRun = run(isWet: false)
        let wetRun = run(isWet: true)
        let stops = dryRun.stops
        let start = stops.first?.hour.date ?? now
        func x(_ date: Date) -> CGFloat { lead + CGFloat(date.timeIntervalSince(start) / 3600) * grid.column }
        width = dryRun.width.rounded(.up)
        height = Self.height(line: line, text: text)
        let end = stops.last?.x ?? lead

        // The sun. Its time takes the place of the hours beside it.
        let suns = days.flatMap { day in
            [(Label.Kind.sunrise, day.sun.sunrise), (.sunset, day.sun.sunset)].compactMap { kind, date in
                date.map { (kind: kind, date: $0, x: x($0)) }
            }
        }.sorted { $0.date < $1.date }
        let clock = Date.FormatStyle.inZone(timeZone).hour().minute().locale(format.locale)
        let nowName = dryRun.startsNow
            ? String(localized: "Now", bundle: bundle, comment: "In place of the time, under the running hour.") : nil
        // One that is still to come is told, however soon.
        let sunLabels = suns.filter { $0.date > min(now, start.addingTimeInterval(1800)) && $0.x < end - 16 }.map {
            let time = $0.date.formatted(clock)
            // Close after now it steps aside.
            let least = nowName.map { lead + (type.smallStrong.width($0) + type.smallStrong.width(time)) / 2 + 5 }
            return Label(kind: $0.kind, text: time, x: max($0.x, least ?? 0))
        }
        labels = Self.labels(
            stops: stops, suns: sunLabels, nowName: nowName, column: grid.column, type: type, timeZone: timeZone,
            locale: format.locale)
        nights = Self.nights(suns.map { ($0.kind == .sunrise, $0.x) }, lead: lead, width: width)

        let shown = stops.map { format.temperature($0.hour.temperature) }
        let widest = shown.map { type.figure.width($0) }.max() ?? 0
        let step = max(2, Int(((widest + 4) / grid.column).rounded(.up)))
        func level(_ run: HourRun, isWet: Bool) -> Level {
            let words = isWet ? run.rain + Self.rainRoom + 5 + 16 * text : run.labels + 8 + 16 * text
            return Level(
                run: run,
                figures: Self.figures(run: run, shown: shown, step: step, suns: sunLabels.map(\.x), text: text),
                words: words)
        }
        dry = level(dryRun, isWet: false)
        wet = level(wetRun, isWet: true)
        symbols = Self.symbols(stops.map(\.hour))
        wetHours = Set(stops.indices.filter { format.showsRain(stops[$0].hour) })

        let room = margin...(width - 24)
        spells = Self.spells(stops.map(\.hour), run: wetRun, x: x, room: room, type: type, format: format)
        words = Self.words(
            run: dryRun, hours: hours, timeZone: timeZone, now: now, room: room, type: type, format: format,
            bundle: bundle)
    }

    /// Whether rain is in sight once the strip has moved by some hours.
    func isWet(from hour: Int) -> Bool {
        let column = dry.run.grid.column
        let first = dry.run.grid.lead + (CGFloat(hour) - 0.5) * column
        let stops = dry.run.stops
        return wetHours.contains { first < stops[$0].x && stops[$0].x < first + CGFloat(sight) * column }
    }

    // MARK: Parts

    private static func labels(
        stops: [HourRun.Stop], suns: [Label], nowName: String?, column: CGFloat, type: WideType, timeZone: TimeZone,
        locale: Locale
    ) -> [Label] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let names = stops.map { HourName.text($0.hour.date, timeZone: timeZone, locale: locale) }
        let widths = names.map { type.small.width($0) }
        // "10 AM" is wider than an hour, so only every second or third one is written then.
        let every = [1, 2, 3, 4, 6, 12].first { CGFloat($0) * column >= (widths.max() ?? 0) + 6 } ?? 12
        var labels: [Label] = suns
        for (index, stop) in stops.enumerated() {
            let now = index == 0 ? nowName : nil
            let isNow = now != nil
            let own = Label(kind: isNow ? .now : .hour, text: now ?? names[index], x: stop.x)
            if !isNow, !calendar.component(.hour, from: stop.hour.date).isMultiple(of: every) { continue }
            let half = (isNow ? type.smallStrong.width(own.text) : widths[index]) / 2
            let isFree = labels.allSatisfy { other in
                let otherHalf = (other.kind == .hour ? type.small : type.smallStrong).width(other.text) / 2
                let least = other.kind == .hour ? 0 : other.kind == .now ? half + otherHalf + 1
                    : max(isNow ? 0 : 32, half + otherHalf + 3)
                return abs(other.x - stop.x) >= least
            }
            if isFree { labels.append(own) }
        }
        return labels.sorted { $0.x < $1.x }
    }

    /// From every sunset to the next sunrise. Where the sun only stays up or down there is none.
    ///
    /// Before the first hour there is no time, only the margin: a night that goes on in that hour fills it, one that
    /// is over by then has nothing in it.
    private static func nights(
        _ suns: [(isRise: Bool, x: CGFloat)], lead: CGFloat, width: CGFloat
    ) -> [ClosedRange<CGFloat>] {
        guard let first = suns.first, let last = suns.last else { return [] }
        var nights: [(CGFloat, CGFloat)] = first.isRise ? [(0, first.x)] : []
        for (sun, next) in zip(suns, suns.dropFirst()) where !sun.isRise && next.isRise {
            nights.append((sun.x, next.x))
        }
        if !last.isRise { nights.append((last.x, width)) }
        return nights.compactMap { start, end in
            let (start, end) = (start > lead ? start : 0, min(width, end))
            return end > lead && end - start > 2 ? start...end : nil
        }
    }

    /// The first hour, then the warmest and the coldest of each day, then every change that has room.
    private static func figures(run: HourRun, shown: [String], step: Int, suns: [CGFloat], text: CGFloat) -> Set<Int> {
        let stops = run.stops
        guard !stops.isEmpty else { return [] }
        let column = run.grid.column
        func isBare(_ index: Int) -> Bool {
            let stop = stops[index]
            return stop.y + 10 + 22 * text < run.labels - 22
                || suns.allSatisfy { abs($0 - stop.x) > sunRoom }
        }
        var told: [Int] = [0]
        func hasRoom(_ index: Int) -> Bool {
            told.allSatisfy { abs(stops[$0].x - stops[index].x) > (CGFloat(step) - 0.5) * column }
        }
        for day in run.days where day.stops.count >= 6 {
            let temperatures = day.stops.map { stops[$0].hour.temperature }
            for extreme in [temperatures.max(), temperatures.min()].compactMap(\.self) {
                if let index = day.stops.first(where: { stops[$0].hour.temperature == extreme && isBare($0) }),
                   hasRoom(index) {
                    told.append(index)
                }
            }
        }
        for index in stops.indices where hasRoom(index) && isBare(index) {
            let before = told.filter { $0 < index }.max() ?? 0
            if shown[before] != shown[index] { told.append(index) }
        }
        return Set(told)
    }

    /// Where the sky changes. A single hour of thin cloud in a clear sky is not worth it.
    private static func symbols(_ hours: [HourForecast]) -> [Symbol] {
        var symbols: [Symbol] = []
        for (index, hour) in hours.enumerated() {
            var name = hour.symbolName
            if hour.condition == .mostlyClear, index > 0, index + 1 < hours.count {
                let beside = [hours[index - 1], hours[index + 1]]
                if beside.allSatisfy({ $0.condition == .clear }) {
                    name = beside.first { $0.isDaylight == hour.isDaylight }?.symbolName ?? name
                }
            }
            guard symbols.last?.name != name else { continue }
            if let last = symbols.last, index - last.index < 2 { continue }
            symbols.append(Symbol(index: index, name: name))
        }
        return symbols
    }

    private static func spells(
        _ hours: [HourForecast], run: HourRun, x: (Date) -> CGFloat, room: ClosedRange<CGFloat>, type: WideType,
        format: WeatherFormat
    ) -> [Spell] {
        let spells = WetSpell.spells(in: hours.filter(format.showsRain))
        let texts = spells.map { (format.rainAmount($0.amount), format.percent($0.chance)) }
        let places = settled(
            zip(spells, texts).map { spell, text in
                // The end is that of the last hour, whose column stands at its start.
                let middle = (x(spell.start) + x(spell.end) - run.grid.column) / 2
                return Place(
                    x: middle, isMiddle: true,
                    width: type.smallStrong.width(text.0) + 5 * type.scale + type.small.width(text.1))
            }, in: room)
        return zip(zip(spells, texts), places).compactMap { spell, place in
            let most = hours.filter { $0.date >= spell.0.start && $0.date < spell.0.end }
                .map { run.drop($0.precipitationAmount) }.max() ?? 0
            return place.map { Spell(amount: spell.1.0, chance: spell.1.1, x: $0, foot: run.rain + most) }
        }
    }

    private static func words(
        run: HourRun, hours: [HourForecast], timeZone: TimeZone, now: Date, room: ClosedRange<CGFloat>,
        type: WideType, format: WeatherFormat, bundle: Bundle
    ) -> [Word] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var words: [(name: String, temperature: String?, place: Place)] = []
        for (index, day) in run.days.enumerated() {
            let first = run.stops[day.stops.lowerBound]
            if index > 0 {
                let name = WeekdayName.text(day.date, timeZone: timeZone, locale: format.locale)
                words.append((name, nil, Place(x: first.x + 1, width: type.strongHourWord.width(name))))
            }
            for part in DayPart.parts(of: day.date, hours: hours, timeZone: timeZone, now: now) {
                let stops = run.stops[day.stops].filter {
                    part.name.clockHours.contains(calendar.component(.hour, from: $0.hour.date))
                }
                guard !stops.isEmpty else { continue }
                let name = bundle.localizedString(forKey: part.name.title.key, value: nil, table: nil)
                let temperature = format.temperature(part.temperature)
                let width = type.hourWord.width(name) + 5 * type.scale + type.strongHourWord.width(temperature)
                words.append((
                    name, temperature, Place(x: stops[stops.count / 2].x, isMiddle: true, width: width)
                ))
            }
        }
        words.sort { $0.place.x < $1.place.x }
        return zip(words, settled(words.map(\.place), in: room)).compactMap { word, place in
            place.map { Word(name: word.name, temperature: word.temperature, x: $0) }
        }
    }

    /// Words that belong to a point: around it, or from it on.
    private struct Place {
        let x: CGFloat
        var isMiddle = false
        let width: CGFloat
    }

    /// The left ends of words that keep to the margins and never run into each other. One without room is `nil`.
    private static func settled(_ places: [Place], in room: ClosedRange<CGFloat>) -> [CGFloat?] {
        var free = room.lowerBound
        return places.map { place in
            let wish = place.isMiddle ? place.x - place.width / 2 : place.x
            let x = min(max(wish < room.lowerBound + 40 ? room.lowerBound : wish, free), room.upperBound - place.width)
            guard x >= free - 0.5 else { return nil }
            free = x + place.width + 16
            return x
        }
    }
}
