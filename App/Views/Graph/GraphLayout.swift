import CoreGraphics
import Foundation
import WeatherFrogKit

/// Where everything of the chart stands. Worked out from the forecast and the room alone, so that tests
/// can tell whether words lie on each other.
///
/// Time runs to the right here. A page that reads from the right turns the finished layout round.
struct GraphLayout: Sendable, Hashable {
    /// One hour.
    struct Spot: Sendable, Hashable, Identifiable {
        let hour: HourForecast
        /// Hours after the first one, a missing one counted too.
        let slot: Int
        let point: CGPoint

        var id: Int { slot }
    }

    struct Label: Sendable, Hashable {
        let text: String
        let font: GraphFont
        let frame: CGRect
    }

    struct Name: Sendable, Hashable {
        let label: Label
        let ink: LinearColor
        /// Behind the words, where the sky alone gives no ink enough contrast.
        var shade: Shade?
    }

    /// A soft patch of black or white.
    struct Shade: Sendable, Hashable {
        let isWhite: Bool
        /// In its middle. Its soft edge leaves at least `edge` of that behind the words.
        let share: Double

        static let edge = 0.85
    }

    struct Symbol: Sendable, Hashable, Identifiable {
        let slot: Int
        let name: String
        let isDaylight: Bool
        let center: CGPoint

        var id: Int { slot }
    }

    struct WindMark: Sendable, Hashable {
        let label: Label
        /// Where it blows to, clockwise from up. `nil` when it is calm.
        let turn: Double?
        /// The middle of the arrow.
        let arrow: CGPoint
    }

    /// The finished words that do not come from numbers.
    struct Words: Sendable, Hashable {
        var now: String
        var today: String
    }

    static let symbolWidth: CGFloat = 30
    static let symbolHeight: CGFloat = 27
    static let arrow: CGFloat = 14
    private static let dayLength = 24

    let stage: GraphStage
    let sky: HourSky
    let spots: [Spot]
    let line: GraphLine
    /// The temperatures at `stage.top` and `stage.low`.
    private let warmest, coldest: Double
    /// The first hour is the running one.
    let startsNow: Bool

    let title: Name
    /// Under it in a large window: that the hours are not those of the device.
    let note: Name?
    let days: [Name]
    let symbols: [Symbol]
    let figures: [Label]
    /// The first one stands under the start of the line.
    let hours: [Label]
    let bars: [CGRect]
    /// Where one would begin, at the labelled hours without rain: the row of an upright phone stays a row.
    let dryHours: [CGPoint]
    let sums: [Label]
    let winds: [WindMark]
    /// Everything that falls is snow.
    let isSnow: Bool
    /// Drawn from right to left, for who reads that way.
    var isMirrored = false

    /// - Parameters:
    ///   - weather: what the page of the place shows for the running hour.
    ///   - window: what the sky fades into where the places stand beside it.
    init(
        meteogram: Meteogram, place: Coordinate, days: [DayForecast], backdrop: Backdrop,
        weather: SkyWeather? = nil, isDark: Bool,
        stage: GraphStage, title: String, note: String? = nil, window: WindowSky? = nil, format: WeatherFormat,
        timeZone: TimeZone, now: Date, words: Words
    ) {
        self.stage = stage
        let start = meteogram.start
        func slot(_ date: Date) -> Double { date.timeIntervalSince(start) / 3600 }
        let points = Self.points(meteogram)

        // The line.
        let runs = Dictionary(grouping: points, by: \.segment).sorted { $0.key < $1.key }.map(\.value)
        let temperatures = points.map(\.hour.temperature)
        let (high, low) = (temperatures.max() ?? 0, temperatures.min() ?? 0)
        // Fewer than nine degrees do not fill the height, or a calm day would look wild.
        let spread = max(9, high - low)
        let highest = (high + low) / 2 + spread / 2
        (warmest, coldest) = (highest, highest - spread)
        let calm = runs.flatMap { GraphLine.calmed($0.map(\.hour.temperature)) }
        let spots = zip(points, calm).map { point, celsius in
            let slot = Int(slot(point.date).rounded())
            return Spot(
                hour: point.hour, slot: slot,
                point: CGPoint(
                    x: stage.x(Double(slot)), y: stage.top + (highest - celsius) / spread * (stage.low - stage.top)))
        }
        self.spots = spots
        var left = spots[...]
        let line = GraphLine(pieces: runs.map { run in
            defer { left = left.dropFirst(run.count) }
            return left.prefix(run.count).map(\.point)
        })
        self.line = line
        startsNow = start <= now

        let weathers = spots.map { spot in
            (spot.slot, HourWeather(
                spot.hour, place: place, format: format, known: spot.slot == 0 && start <= now ? weather : nil))
        }
        let sky = HourSky(
            backdrop: backdrop, isDark: isDark, place: place, start: start,
            hours: Dictionary(weathers, uniquingKeysWith: { first, _ in first }),
            isDayNow: start <= now ? weather?.isDaylight : nil, isMoving: stage.isMoving)
        self.sky = sky

        // Names on the sky. Over moving hours they stand still, see `HourNames`.
        let inks = stage.isMoving ? nil : SkyInk(sky: sky, stage: stage, window: window)
        let titleFont = GraphFont(
            size: stage.titleSize, weight: .semibold,
            tracking: (stage.kind == .wide ? -0.025 : -0.02) * stage.titleSize)
        // It leaves the first day its room, and that day its name if half of it is still to come.
        var titleWidth = min(titleFont.width(title), max(100, stage.x(10) - stage.title.x))
        var titleSpace: CGFloat = 28
        let dayEnd = meteogram.midnights.first { $0 > start }.map(slot) ?? 0
        if stage.kind != .stacked, dayEnd >= 13 {
            let nameFont = stage.type.nameFont
            let today = GraphFont(
                size: min(nameFont.size, GraphType().name), weight: nameFont.weight, tracking: 0).width(words.today)
            let room = stage.x(dayEnd - 1) + 4 - today - stage.title.x
            titleWidth = min(titleWidth, room - 12)
            titleSpace = min(titleSpace, room - titleWidth)
        }
        let titleFrame = CGRect(origin: stage.title, size: CGSize(width: titleWidth, height: stage.titleLine))
        let titleLabel = Label(text: title, font: titleFont, frame: titleFrame)
        var noteLabel: Label?
        if stage.kind == .wide, let note {
            let font = stage.type.noteFont
            let width = min(font.width(note), stage.last - stage.note.x)
            noteLabel = Label(
                text: note, font: font,
                frame: CGRect(origin: stage.note, size: CGSize(width: width, height: stage.type.bodyLine)))
        }
        if let inks {
            // Both lines in one ink, that of the name.
            let ink = inks.ink([titleFrame, noteLabel?.frame].compactMap(\.self))
            self.title = inks.name(titleLabel, in: ink.color)
            self.note = noteLabel.map { inks.name($0, in: ink.color) }
            let free = stage.kind == .stacked ? stage.margin : titleFrame.maxX + titleSpace
            self.days = Self.dayNames(
                meteogram: meteogram, days: days, spots: spots, stage: stage, inks: inks, free: free, format: format,
                timeZone: timeZone, startsNow: start <= now, today: words.today)
        } else {
            self.title = Name(label: titleLabel, ink: LinearColor(red: 1, green: 1, blue: 1))
            self.note = nil
            self.days = []
        }

        // Symbols and rows.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let clocks = spots.map { calendar.component(.hour, from: $0.hour.date) }
        /// The hours of the clock that have a mark. Where a clock is turned back the same hour comes twice, and
        /// a mark that finds no room of `width` after the one before it is left out.
        func marks(every step: Int, width: CGFloat, after first: Int = stage.isMoving ? 1 : 3) -> [Int] {
            let offset = step == 3 ? 0 : step == 24 ? 15 : 3
            var marks: [Int] = []
            for index in spots.indices where spots[index].slot > first && clocks[index] % step == offset {
                if let last = marks.last, spots[index].point.x - spots[last].point.x < width { continue }
                marks.append(index)
            }
            return marks
        }
        /// The closest marks that leave their widest word its room.
        func step(_ width: CGFloat, from steps: [Int]) -> Int {
            steps.first { CGFloat($0) * stage.hourWidth >= width } ?? 24
        }
        let lastSlot = spots.last?.slot ?? 0
        func isClear(_ index: Int, by room: CGFloat) -> Bool {
            !stage.isMoving || spots[index].point.x - stage.first > room
        }
        symbols = marks(
            every: step(Self.symbolWidth, from: stage.isMoving ? [3, 6, 12] : [6, 12]), width: Self.symbolWidth,
            after: 1)
            .filter { stage.isMoving ? spots[$0].slot < lastSlot && isClear($0, by: 24) : spots[$0].slot < 70 }
            .map { Self.symbol(at: $0, in: spots, line: line, stage: stage) }

        let small = stage.type.smallLine
        let hourFont = stage.type.hourFont
        func time(_ spot: Spot) -> String { Self.hourName(spot.hour.date, format: format, timeZone: timeZone) }
        let firstText = start <= now ? words.now : spots.first.map(time) ?? ""
        let firstHour = Label(
            text: firstText, font: stage.type.smallFont,
            frame: CGRect(
                x: stage.first - 12, y: stage.hours, width: stage.type.smallFont.width(firstText), height: small))
        let widestHour = spots.map { hourFont.width(time($0)) }.max() ?? 0
        let steps = switch stage.kind {
        case .side, .upright: stage.isMoving ? [3, 6, 12] : [6, 12]
        case .wide: stage.hourWidth >= 8 ? [3, 6, 12] : [6, 12]
        case .stacked: stage.isMoving ? [3, 6, 12] : [12]
        }
        let hourMarks = marks(every: step(widestHour + 6, from: steps), width: widestHour + 6)
        let labelled = hourMarks.compactMap { index -> (slot: Int, label: Label)? in
            let text = time(spots[index])
            let label = Self.centered(
                text, hourFont, at: spots[index].point.x, y: stage.hours, height: small)
            guard isClear(index, by: 40) else { return nil }
            return label.frame.minX < firstHour.frame.maxX + 5 || label.frame.maxX > stage.end
                ? nil : (spots[index].slot, label)
        }
        hours = [firstHour] + labelled.map(\.label)

        if stage.kind == .stacked {
            winds = []
        } else {
            let values = spots.map { spot -> String? in
                spot.hour.wind.speed.isFinite ? format.windParts(spot.hour.wind.speed).value : nil
            }
            let font = stage.type.smallFont
            let widest = values.compactMap { $0.map(font.width) }.max() ?? 0
            let room = widest + Self.arrow + 9
            let steps = stage.isMoving && stage.hourWidth * 3 >= 40 ? [3, 6, 12] : [6, 12]
            winds = marks(every: step(room, from: steps), width: room).compactMap { index in
                guard isClear(index, by: 40), let value = values[index] else { return nil }
                let wind = spots[index].hour.wind
                let isCalm = WindFrom(wind).map { $0 == .calm } ?? true
                let width = font.width(value)
                let whole = width + (isCalm ? 0 : Self.arrow + 3)
                let left = spots[index].point.x - whole / 2
                guard left + whole <= stage.end else { return nil }
                return WindMark(
                    label: Label(
                        text: value, font: font,
                        frame: CGRect(x: left + whole - width, y: stage.wind, width: width, height: small)),
                    turn: isCalm ? nil : wind.direction + 180,
                    arrow: CGPoint(x: left + Self.arrow / 2, y: stage.wind + small / 2))
            }
        }

        figures = Self.figures(spots: spots, line: line, stage: stage, calendar: calendar, format: format)

        // Rain and snow.
        let wet = spots.filter { $0.hour.precipitationAmount.isFinite && format.showsRain($0.hour.precipitationAmount) }
        // A drizzle must not look like a downpour only because nothing heavier follows.
        let most = max(1.8, wet.map(\.hour.precipitationAmount).max() ?? 0)
        let barWidth = stage.isMoving
            ? min(10, stage.hourWidth * 0.72)
            : min(max(stage.hourWidth - 1.7, min(4, stage.hourWidth * 0.77)), 10)
        let bars = wet.map { spot in
            CGRect(
                x: spot.point.x - barWidth / 2, y: stage.rain, width: barWidth,
                height: max(6, spot.hour.precipitationAmount / most * stage.rainRoom))
        }
        self.bars = bars
        let wetSlots = Set(wet.map(\.slot))
        dryHours = bars.isEmpty || stage.kind != .upright ? [] : ([0] + labelled.map(\.slot))
            .filter { !wetSlots.contains($0) }
            .map { CGPoint(x: stage.x(Double($0)), y: stage.rain) }
        isSnow = !wet.isEmpty && wet.allSatisfy { $0.hour.precipitation == .snow }
        sums = Self.sums(
            WetSpell.spells(in: wet.map(\.hour)), start: start, wet: wet, bars: bars, stage: stage, format: format)
    }

    private static func points(_ meteogram: Meteogram) -> [Meteogram.Point] {
        let end = meteogram.start.addingTimeInterval((Double(GraphStage.hourCount) - 0.5) * 3600)
        return meteogram.points.filter { $0.date < end }
    }

    /// The last hour there is, counted from the first.
    static func lastSlot(_ meteogram: Meteogram) -> Int {
        points(meteogram).last.map { Int(($0.date.timeIntervalSince(meteogram.start) / 3600).rounded()) } ?? 0
    }

    /// Whether no hour has rain or snow.
    static func isDry(_ meteogram: Meteogram, format: WeatherFormat) -> Bool {
        !points(meteogram).contains {
            $0.hour.precipitationAmount.isFinite && format.showsRain($0.hour.precipitationAmount)
        }
    }

    // MARK: Reading

    /// The hour a finger points at, or none beside the chart and within a gap.
    func spot(at x: CGFloat) -> Spot? {
        let slot = Int(stage.slot(x).rounded())
        return spots.first { $0.slot == slot }
    }

    /// The hour some hours before or after another, as the arrow keys walk. A gap is stepped over.
    func spot(_ step: Int, from slot: Int?) -> Spot? {
        let from = slot ?? spots.first?.slot ?? 0
        let goal = from + step
        return step > 0 ? spots.first { $0.slot >= goal } ?? spots.last : spots.last { $0.slot <= goal } ?? spots.first
    }

    /// Whether the reading line at `x` would cross these words, which then step aside.
    static func crosses(_ x: CGFloat, _ label: Label) -> Bool {
        abs(label.frame.midX - x) < label.frame.width / 2 + 5
    }

    /// The temperature the line has at a height.
    func celsius(at y: CGFloat) -> Double {
        warmest + (coldest - warmest) * Double((y - stage.top) / (stage.low - stage.top))
    }

    // MARK: From right to left

    /// The layout runs to the right. For who reads from the right it is turned round here.
    func x(_ x: CGFloat) -> CGFloat { isMirrored ? stage.size.width - x : x }

    func frame(_ frame: CGRect) -> CGRect {
        isMirrored
            ? CGRect(x: stage.size.width - frame.maxX, y: frame.minY, width: frame.width, height: frame.height)
            : frame
    }

    // MARK: Pieces

    private static func centered(
        _ text: String, _ font: GraphFont, at x: CGFloat, y: CGFloat, height: CGFloat
    ) -> Label {
        let width = font.width(text)
        return Label(text: text, font: font, frame: CGRect(x: x - width / 2, y: y, width: width, height: height))
    }

    /// The hour alone: "9", not "09" or "9 Uhr", and "9 AM" where the clock has twelve. Some places are half
    /// an hour off, so their hours do not start on the hour and need their minutes.
    private static func hourName(_ date: Date, format: WeatherFormat, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard calendar.component(.minute, from: date) == 0 else {
            return date.formatted(Date.FormatStyle(timeZone: timeZone).hour().minute().locale(format.locale))
        }
        switch format.locale.hourCycle {
        case .zeroToTwentyThree, .oneToTwentyFour:
            return calendar.component(.hour, from: date).formatted(.number.locale(format.locale))
        default:
            return date.formatted(Date.FormatStyle(timeZone: timeZone).hour().locale(format.locale))
        }
    }

    /// The weather of six hours: their rain, if there is any worth a word, else the hour's own.
    private static func symbol(at index: Int, in spots: [Spot], line: GraphLine, stage: GraphStage) -> Symbol {
        let spot = spots[index]
        // Over moving hours there is one every three hours.
        let reach = stage.isMoving ? -1..<2 : -3..<3
        let near = spots.filter { reach.contains($0.slot - spot.slot) }
        // No moon by day and no sun at night.
        func fits(_ other: Spot) -> Bool {
            other.hour.isDaylight == spot.hour.isDaylight
                || !["sun", "moon"].contains { other.hour.symbolName.contains($0) }
        }
        let wettest = near.filter(fits)
            .max { $0.hour.precipitationAmount < $1.hour.precipitationAmount }
        let shown = wettest.flatMap { $0.hour.precipitationAmount > 0.3 ? $0 : nil } ?? spot
        // Over the whole width of the symbol, which in narrow windows is more than these hours.
        let half: CGFloat = stage.isMoving ? 17 : 12
        let beside = stage.isMoving ? Int((half / stage.hourWidth).rounded(.up)) : 2
        let hours = spots.filter { abs($0.slot - spot.slot) <= beside }.map(\.point.y).min() ?? spot.point.y
        let top = min(hours, line.highest(spot.point.x - half...spot.point.x + half))
        return Symbol(
            slot: spot.slot, name: shown.hour.symbolName, isDaylight: spot.hour.isDaylight,
            center: CGPoint(x: spot.point.x, y: top - 40 + symbolHeight / 2))
    }

    /// A figure where the line turns: on every hill and in every valley, and always at the warmest and the
    /// coldest hour of a day. The largest texts have room for the days' alone.
    ///
    /// The line is smoothed, so it can turn an hour or two beside the one that has the value. In a large window that
    /// can be seen: there the figure stands at the hour it is true for.
    private static func figures(
        spots: [Spot], line: GraphLine, stage: GraphStage, calendar: Calendar, format: WeatherFormat
    ) -> [Label] {
        struct Turn {
            let index: Int
            let isHill: Bool
            /// The first hour of the level stretch it belongs to, for a day's extreme within that day.
            let start: Int
        }
        func near(_ index: Int, _ reach: ClosedRange<Int>) -> [Spot] {
            spots.filter { reach.contains($0.slot - spots[index].slot) }
        }
        let byDay = Dictionary(grouping: spots) { calendar.startOfDay(for: $0.hour.date) }
        var turns: [Turn] = []
        var extremes: [Turn] = []
        // Up is less. A level stretch has one figure, whatever the last decimals say.
        let level: CGFloat = 0.001
        var starts = Array(spots.indices)
        for index in spots.indices.dropFirst()
        where spots[index].slot == spots[index - 1].slot + 1
            && abs(spots[index].point.y - spots[index - 1].point.y) <= level {
            starts[index] = starts[index - 1]
        }
        let dayStarts = Dictionary(
            spots.indices.map { (calendar.startOfDay(for: spots[$0].hour.date), $0) }, uniquingKeysWith: min)
        func isHighest(_ y: CGFloat, _ all: [CGFloat]) -> Bool { all.allSatisfy { y <= $0 + level } }
        func isLowest(_ y: CGFloat, _ all: [CGFloat]) -> Bool { all.allSatisfy { y >= $0 - level } }
        let inner = 3..<max(3, stage.isMoving ? (spots.last?.slot ?? 0) - 1 : 70)
        for index in spots.indices where inner.contains(spots[index].slot) {
            let spot = spots[index]
            let heights = near(index, -8...8).map(\.point.y)
            let close = near(index, -2...2).map(\.point.y)
            if isHighest(spot.point.y, heights) {
                turns.append(Turn(index: index, isHill: true, start: starts[index]))
            } else if isLowest(spot.point.y, heights) {
                turns.append(Turn(index: index, isHill: false, start: starts[index]))
            }
            let date = calendar.startOfDay(for: spot.hour.date)
            let day = (byDay[date] ?? []).map(\.hour.temperature)
            guard day.count > 9 else { continue }
            let start = max(starts[index], dayStarts[date] ?? 0)
            if spot.hour.temperature == day.max(), isHighest(spot.point.y, close) {
                extremes.append(Turn(index: index, isHill: true, start: start))
            } else if spot.hour.temperature == day.min(), isLowest(spot.point.y, close) {
                extremes.append(Turn(index: index, isHill: false, start: start))
            }
        }

        /// The closest hour that has this value, rather on the same day.
        func own(_ value: Double, by index: Int) -> Int {
            let day = calendar.startOfDay(for: spots[index].hour.date)
            return spots.indices
                .filter { abs(spots[$0].slot - spots[index].slot) <= 2 && spots[$0].hour.temperature == value }
                .min { one, other in
                    func far(_ hour: Int) -> Int {
                        abs(spots[hour].slot - spots[index].slot)
                            + (calendar.isDate(spots[hour].hour.date, inSameDayAs: day) ? 0 : 3)
                    }
                    return far(one) < far(other)
                } ?? index
        }

        let dot = spots.first.map { CGRect(x: $0.point.x - 11, y: $0.point.y - 11, width: 22, height: 22) } ?? .null
        var kept: [Label] = []
        var said: Set<Int> = []
        var told: [(index: Int, text: String)] = []
        /// The same number stands on this day already, on the same hill: a dip of one degree does not make two of it.
        /// Where all of the hours are seen at once, once is enough.
        func isTold(_ text: String, at index: Int) -> Bool {
            stage.kind == .wide && told.contains { other in
                other.text == text
                    && calendar.isDate(spots[other.index].hour.date, inSameDayAs: spots[index].hour.date)
                    && spots[min(other.index, index)...max(other.index, index)]
                        .allSatisfy { abs($0.hour.temperature - spots[index].hour.temperature) <= 1 }
            }
        }
        for turn in stage.kind == .stacked ? extremes : turns + extremes where !said.contains(turn.start) {
            let values = near(turn.index, -2...2).map(\.hour.temperature)
            let value = (turn.isHill ? values.max() : values.min()) ?? 0
            let index = stage.kind == .wide ? own(value, by: turn.index) : turn.index
            let center = spots[index].point.x + 2
            let text = format.temperature(value)
            if isTold(text, at: index) { continue }
            let width = stage.type.nameFont.width(text)
            let least: CGFloat = stage.isMoving ? 52 : 44
            func isFree(_ middle: CGFloat) -> Bool {
                kept.allSatisfy { abs($0.frame.midX - middle) > max(least, ($0.frame.width + width) / 2 + 6) }
            }
            guard isFree(center) else { continue }
            let beside = near(index, -2...2).map(\.point.y).max() ?? 0
            let inside = max(0, stage.start + width / 2 - center)
            // In a large window it stands at its own hour, also beside a missing one.
            let gaps = stage.kind == .wide ? [] : line.gaps
            func isOnLine(_ middle: CGFloat) -> Bool {
                !gaps.contains { $0.overlaps(middle - width / 2...middle + width / 2) }
            }
            // Before a missing hour the other way.
            let back = gaps.isEmpty ? [] : Array(stride(from: inside - 4, through: inside - 40, by: -4))
            for shift in Array(stride(from: inside, through: inside + (gaps.isEmpty ? 24 : 40), by: 4)) + back
            where center + shift + width / 2 <= stage.end && isFree(center + shift) && isOnLine(center + shift) {
                let middle = center + shift
                // Under the line for its whole width, however steep that is.
                let edge = line.lowest(middle - width / 2...middle + width / 2)
                // Beside a steep side the hours of a large window lie far below the figure's own line.
                let deep = stage.kind == .wide ? min(beside + 8, edge + 14) : beside + 8
                let label = centered(
                    text, stage.type.nameFont, at: middle, y: max(deep, edge + (gaps.isEmpty ? 4 : 10)),
                    height: stage.type.figureLine)
                if !label.frame.intersects(dot) {
                    kept.append(label)
                    said.insert(turn.start)
                    told.append((index, text))
                    break
                }
            }
        }
        return kept.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// Each spell of rain says its sum once, under its columns: where a break parts them, under those that rain most.
    /// A short break does not make two of one, and neither do words that would touch.
    private static func sums(
        _ spells: [WetSpell], start: Date, wet: [Spot], bars: [CGRect], stage: GraphStage, format: WeatherFormat
    ) -> [Label] {
        var runs: [(from: CGFloat, to: CGFloat, amount: Double)] = []
        for (index, spot) in wet.enumerated() {
            let (x, amount) = (spot.point.x, spot.hour.precipitationAmount)
            if let run = runs.last, wet[index - 1].slot == spot.slot - 1 {
                runs[runs.count - 1] = (run.from, x, run.amount + amount)
            } else {
                runs.append((x, x, amount))
            }
        }
        struct Spell {
            var from, to: CGFloat
            var amount: Double
        }
        func label(_ spell: Spell) -> Label {
            let text = format.rainAmount(spell.amount)
            let half = stage.type.sumFont.width(text) / 2
            // Clear of the readout before them, and of the safe edge after them.
            let right = stage.isMoving ? stage.size.width - 40 : min(stage.last - 9, stage.end - half)
            let left = max(stage.first + 18, stage.start + half)
            let run = runs.filter { $0.from >= spell.from - 1 && $0.to <= spell.to + 1 }.max { $0.amount < $1.amount }
            let middle = run.map { ($0.from + $0.to) / 2 } ?? (spell.from + spell.to) / 2
            let center = min(max(middle, left), right)
            let above = min(spell.from, center - half)...max(spell.to, center + half)
            let longest = bars.filter { above.overlaps($0.minX...$0.maxX) }.map(\.maxY).max()
            return centered(
                text, stage.type.sumFont, at: center, y: (longest ?? stage.rain) + 3, height: stage.type.smallLine)
        }
        var joined: [Spell] = []
        for spell in spells {
            let first = spell.start.timeIntervalSince(start) / 3600
            let last = spell.end.timeIntervalSince(start) / 3600 - 1
            var next = Spell(from: stage.x(first), to: stage.x(last), amount: spell.amount)
            while let before = joined.last {
                let isClose = next.from - before.to < 7 * stage.hourWidth - 0.01
                let touches = label(before).frame.maxX + 6 > label(next).frame.minX
                guard isClose || touches else { break }
                joined.removeLast()
                next = Spell(from: before.from, to: next.to, amount: before.amount + next.amount)
            }
            joined.append(next)
        }
        return joined.map(label)
    }

    /// Every day with half its hours on the chart has its name over them, short where there is no room. It
    /// moves to where one of the inks can be read. In large text all names get smaller together, and only
    /// where that does not help either has one a shade behind it. A shorter day has a name if it can.
    private static func dayNames(
        meteogram: Meteogram, days: [DayForecast], spots: [Spot], stage: GraphStage, inks: SkyInk, free: CGFloat,
        format: WeatherFormat, timeZone: TimeZone, startsNow: Bool, today: String
    ) -> [Name] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        func x(_ date: Date) -> CGFloat { stage.x(date.timeIntervalSince(meteogram.start) / 3600) }
        func weekday(_ date: Date, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
            var style = Date.FormatStyle(locale: format.locale, calendar: calendar, timeZone: timeZone).weekday(width)
            style.capitalizationContext = .beginningOfSentence
            return date.formatted(style)
        }
        let lastDate = spots.last?.hour.date ?? meteogram.start
        let starts = [calendar.startOfDay(for: meteogram.start)]
            + meteogram.midnights.filter { $0 > meteogram.start }

        /// All names in one size, whether half a day or more is left without one, and whether one needs a shade.
        func names(_ font: GraphFont) -> (names: [Name], isWhole: Bool, isClear: Bool) {
            var (names, isWhole, isClear) = ([Name](), true, true)
            for (index, start) in starts.enumerated() {
                guard let day = calendar.dateInterval(of: .day, for: start) else { continue }
                let first = max(day.start, meteogram.start)
                let last = min(day.end.addingTimeInterval(-3600), lastDate)
                let length = last.timeIntervalSince(first)
                guard length >= 6 * 3600 else { continue }
                let isToday = index == 0 && startsNow
                let short = isToday ? today : weekday(start, .abbreviated)
                let right = min(x(last) + 4, stage.namesEnd + 2)
                // Where the close button stands over a day that has only begun, its name may begin a little earlier.
                let early = stage.kind == .wide ? min(max(font.width(short) - right + x(first) - 2, 0), 22) : 0
                let left = max(free, x(first) - 2 - early, names.last.map { $0.label.frame.maxX + 12 } ?? 0)
                // Before sunrise there is mostly night, on which a long name would be lost.
                let sunrise = days.first { calendar.isDate($0.date, inSameDayAs: start) }?.sun.sunrise
                let light = max(left, min(sunrise.map { x($0.addingTimeInterval(0.6 * 3600)) } ?? 0, right - 44))
                let middle = x(day.start.addingTimeInterval(day.duration / 2 + 0.6 * 3600))

                func place(_ text: String, in black: Bool = false, from left: CGFloat = left) -> Name? {
                    let width = font.width(text)
                    guard right - left >= width else { return nil }
                    let own = max(middle, left + width / 2, x(first) - 2 + width / 2)
                    let frame = CGRect(
                        x: min(own, right - width / 2) - width / 2, y: stage.names, width: width,
                        height: stage.type.nameLine)
                    let (readable, ink) = inks.readable(frame, within: left...right, black: black)
                    return inks.name(Label(text: text, font: font, frame: readable), in: ink.color)
                }
                let full = isToday ? today : weekday(start, .wide)
                let whole = font.width(full) + 4 > right - light ? nil : full
                // In the inks of the page if possible, and in black only where neither will do.
                let texts = [whole, short].compactMap(\.self)
                var tries = texts.compactMap { place($0) } + texts.compactMap { place($0, in: true) }
                // The sky of the first hour goes on before it: towards evening the name of that day may begin there.
                if stage.kind == .wide, index == 0, let before = place(short, from: max(free, left - 22)) {
                    tries.append(before)
                }
                let least = tries.min { ($0.shade?.share ?? 0) < ($1.shade?.share ?? 0) }
                // In a large window also a day of six hours, or "Today" would be missing in the afternoon.
                let isLong = length >= 12 * 3600 || stage.kind == .wide
                if let best = tries.first(where: { $0.shade == nil }) ?? (isLong ? least : nil) {
                    names.append(best)
                    if best.shade != nil { isClear = false }
                } else if length >= 12 * 3600 {
                    isWhole = false
                }
            }
            return (names, isWhole, isClear)
        }

        let drawn = stage.type.nameFont
        let smallest = min(drawn.size, GraphType().name)
        var best: (names: [Name], isWhole: Bool) = ([], false)
        for step in stride(from: 1, to: 0.25, by: -0.1) where drawn.size * (step + 0.1) > smallest {
            let scale = max(step, smallest / drawn.size)
            let found = names(GraphFont(
                size: drawn.size * scale, weight: drawn.weight, tracking: drawn.tracking * scale))
            if found.isWhole, found.isClear { return found.names }
            // The largest one with all names, or else the smallest.
            if !best.isWhole { best = (found.names, found.isWhole) }
        }
        return best.names
    }
}

/// The sky of the whole window, seen where that of the chart is thin.
struct WindowSky: Sendable, Hashable {
    let fields: [SkyField]
    let light: WideLight
    /// Where the chart begins, from the edge of the window that is read first.
    let origin: CGFloat
    /// The colours of the clouds that close it.
    var cover: SkyTones?

    /// At a place of the chart, which runs to the right here too.
    func light(x: CGFloat, y: CGFloat) -> LinearColor {
        WideColors(fields: fields, light: light, cover: cover, isUnderChart: true)
            .light(x: light.isMirrored ? light.size.width - origin - x : origin + x, y: y)
    }
}

/// Finds an ink that can be read on the sky, and a place where one can.
struct SkyInk: Sendable {
    /// What small text needs.
    static let enough = 4.5
    /// A little more, so that a name does not stand on the very edge.
    private static let good = 5.0

    private static let step: CGFloat = 3

    let sky: HourSky
    let stage: GraphStage
    /// What is behind the sky where it fades.
    let window: WindowSky?
    /// The sky at every few points from the left edge.
    private let columns: [HourSky.Column]

    init(sky: HourSky, stage: GraphStage, window: WindowSky? = nil) {
        self.sky = sky
        self.stage = stage
        self.window = window
        columns = stride(from: CGFloat(0), through: stage.size.width + Self.step, by: Self.step)
            .map { sky.column(stage.slot($0)) }
    }

    private static let white = LinearColor(red: 1, green: 1, blue: 1)
    private static let black = LinearColor(red: 0, green: 0, blue: 0)

    private var inks: [LinearColor] {
        [Self.white, Palette(sky.backdrop == .heat ? .heat : .sun, isDark: false).words]
    }

    /// The worst contrast an ink has anywhere behind some words.
    func contrast(_ ink: LinearColor, _ frame: CGRect, on shade: GraphLayout.Shade? = nil) -> Double {
        var worst = Double.infinity
        let rows = [frame.minY + 2, frame.maxY - 2].map { y in (y: y, share: stage.skyShare(y)) }
        let first = max(0, Int(frame.minX / Self.step)), last = Int((frame.maxX / Self.step).rounded(.up))
        for index in columns.indices.dropFirst(first).prefix(last - first + 1) {
            let x = CGFloat(index) * Self.step
            for row in rows {
                var light = columns[index].light(down: row.share)
                if let window, x < stage.fade {
                    light = window.light(x: x, y: row.y).covered(by: light, stage.skyThickness(x))
                }
                worst = min(worst, ink.contrast(shade.map(light.under) ?? light))
            }
        }
        return worst
    }

    /// Some words in an ink, with a shade behind them if they need one.
    func name(_ label: GraphLayout.Label, in ink: LinearColor) -> GraphLayout.Name {
        var name = GraphLayout.Name(label: label, ink: ink)
        guard contrast(ink, label.frame) < Self.enough else { return name }
        let isWhite = ink.luminance < 0.5
        for share in stride(from: 0.05, through: 1, by: 0.05) {
            let shade = GraphLayout.Shade(isWhite: isWhite, share: share)
            name.shade = shade
            if contrast(ink, label.frame, on: shade) >= Self.enough { break }
        }
        return name
    }

    /// One for all of these words.
    func ink(_ frames: [CGRect]) -> (color: LinearColor, contrast: Double) {
        let best = best(inks, frames)
        // Between the two, where neither will do, black does.
        return best.contrast < Self.enough ? self.best([best.color, Self.black], frames) : best
    }

    private func best(_ inks: [LinearColor], _ frames: [CGRect]) -> (color: LinearColor, contrast: Double) {
        inks.reduce((Self.white, 0)) { best, ink in
            let contrast = frames.map { contrast(ink, $0) }.min() ?? 0
            return contrast > best.1 ? (ink, contrast) : best
        }
    }

    /// The nearest place where the words can be read, or else the best one.
    func readable(
        _ frame: CGRect, within room: ClosedRange<CGFloat>, black: Bool
    ) -> (frame: CGRect, ink: (color: LinearColor, contrast: Double)) {
        var best = (frame: frame, ink: (color: Self.white, contrast: 0.0))
        for step in stride(from: CGFloat(0), through: 120, by: 3) {
            for shift in step == 0 ? [0] : [step, -step] {
                let moved = frame.offsetBy(dx: shift, dy: 0)
                guard moved.minX >= room.lowerBound - 0.01, moved.maxX <= room.upperBound + 0.01 else { continue }
                let ink = self.best(black ? [Self.black] : inks, [moved])
                if ink.contrast >= Self.good { return (moved, ink) }
                if ink.contrast > best.ink.contrast { best = (moved, ink) }
            }
        }
        return best
    }
}

extension LinearColor {
    /// With a shade laid over it, mixed as the screen mixes: in sRGB and not in light.
    func under(_ shade: GraphLayout.Shade) -> LinearColor {
        func mix(_ value: Double) -> Double {
            let shown = value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
            let share = shade.share * GraphLayout.Shade.edge
            let mixed = shown * (1 - share) + (shade.isWhite ? share : 0)
            return mixed <= 0.04045 ? mixed / 12.92 : pow((mixed + 0.055) / 1.055, 2.4)
        }
        return LinearColor(red: mix(red), green: mix(green), blue: mix(blue))
    }
}
