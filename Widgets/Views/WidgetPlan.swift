import SwiftUI
import WeatherFrogKit

/// Where everything of a widget stands, in points from its upper left corner. Each family makes its own from
/// the content and the size alone, and one view draws them all.
struct WidgetPlan: Sendable, Equatable {
    /// How much of the big number the frog may hide, in one place: 0 makes the number smaller instead, until he
    /// no longer touches it.
    static let frogMayCover: CGFloat = 1.0 / 8

    /// Which of the page's colours.
    enum Ink: Sendable, Hashable {
        /// Words on the sky, and high and low there.
        case sky, range
        /// Words on the sheet, and the blue of rain.
        case ink, ink2, blue
        /// Words on the orange of a warning.
        case onWarning
    }

    enum Side: Sendable, Hashable {
        case leading, center, trailing
    }

    /// One line of words.
    struct Line: Sendable, Hashable {
        var text: String
        var type: WidgetType
        var ink: Ink
        /// Of the side it is held at.
        var x: CGFloat
        var y: CGFloat
        var side = Side.leading
        /// The width it was given, when the end may give way. Only the name of a place may.
        var room: CGFloat?

        var width: CGFloat { min(type.width(of: text), room ?? .infinity) }
        var frame: CGRect {
            let left = switch side {
            case .leading: x
            case .center: x - width / 2
            case .trailing: x - width
            }
            return CGRect(x: left, y: y, width: width, height: type.line)
        }
    }

    /// An SF Symbol, held at its middle.
    struct Symbol: Sendable, Hashable {
        var name: String
        var size: CGFloat
        var middle: CGPoint
        /// `nil` for the weather's own colours.
        var ink: Ink?
    }

    struct Number: Sendable, Equatable {
        var figure: TemperatureFigure
        var x, y: CGFloat
        var bottom: CGFloat { y + figure.height }
    }

    struct Sheet: Sendable, Hashable {
        var frame: CGRect
        var corner: CGFloat
        /// How far down the light of its edge reaches.
        var fall: CGFloat
        var isWarning = false
    }

    struct Frog: Sendable, Hashable {
        var x: CGFloat
        /// The edge his chin rests on.
        var rim: CGFloat
        var width: CGFloat
        /// His size over that of his picture.
        var scale: CGFloat { width / Stage.frogPicture.width }
        /// How far he rises above the edge.
        var height: CGFloat { Stage.frogChin * scale }
        /// Left end of what is high enough to touch the number: his eye, not his hand.
        var eye: CGFloat { x + width * 0.26 }
        /// The very edge of his eye in the picture, open or closed. The distance in one colour counts from here.
        var eyeEdge: CGFloat { x + width * 0.245 }
        var frame: CGRect {
            CGRect(x: x, y: rim - height, width: width, height: Stage.frogPicture.height * scale)
        }
    }

    /// A line whose ends bend down and fade out.
    struct Ledge: Sendable, Hashable {
        var y: CGFloat
        /// How far down its ends can be seen.
        var fall: CGFloat
    }

    /// The mark of the weather service.
    struct Mark: Sendable, Hashable {
        var x, y, height: CGFloat
        var ink: Ink
        /// The margin it stands at. What is narrower than its room is held there.
        var side = Side.trailing
        /// Of the mark itself, 231 to 42.
        static let ratio: CGFloat = 5.5
        var width: CGFloat { height * Self.ratio }
    }

    /// What stands beside the mark: when an old forecast was made, or that the weather is made up.
    struct MarkWord: Sendable, Hashable {
        static let type = WidgetType(size: 11, line: 13, weight: .semibold, tracking: 0)
        static let clock = "clock.arrow.circlepath"
        /// How much wider than the mark it may be under it. "10:24 AM" just fits there on the Lock Screen.
        static let overhang: CGFloat = 7.5

        /// With the symbol of a past time before it, where there is no room to say what the time is.
        var hasClock = false
        var text: String
        /// Of the symbol, with the air after it.
        var lead: CGFloat { hasClock ? 15.5 : 0 }
        var width: CGFloat { lead + Self.type.width(of: text) }
    }

    let size: CGSize
    /// How far down the sky counts as one.
    var horizon: CGFloat = 0
    /// The same under a light sunny sky, whose warm lower part is to show more.
    var sunnyHorizon: CGFloat = 0
    var sheets: [Sheet] = []
    var frog: Frog?
    var number: Number?
    var lines: [Line] = []
    var symbols: [Symbol] = []
    var mark: Mark?
    var hours: HoursPlan?
    var days: DaysPlan?
    /// A field to look for a town, only drawn.
    var field: CGRect?
    /// The line the frog of the Lock Screen holds.
    var ledge: Ledge?
    /// The type of a warning's title.
    private(set) var titleType: WidgetType?

    /// Nothing falls in front of these.
    var words: [CGRect] {
        lines.map(\.frame) + clocks
            + (mark.map { [CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height)] } ?? [])
    }

    /// Where the ink of the symbol before a time lies.
    var clocks: [CGRect] {
        symbols.filter { $0.name == MarkWord.clock }.map { symbol in
            CGRect(x: symbol.middle.x - 7, y: symbol.middle.y - 5.5, width: 12.5, height: 11.7)
        }
    }

    // MARK: Pieces that several families have

    /// What a plan is made from.
    struct Request: Sendable, Hashable {
        var content: WidgetContent
        var size: CGSize
        /// One colour: the frog may not touch the number, or the two run together.
        var isFlat = false
        var typeSize = DynamicTypeSize.large

        /// From the size asked for down to the drawn one.
        var scales: [CGFloat] {
            Array(stride(from: typeSize.widgetScale, to: 1, by: -0.04)) + [1]
        }

        /// One for each way to word the warning. The first that has room is drawn.
        var wordings: [Request] {
            guard let warning = content.warning else { return [self] }
            return warning.wordings.map { wording in
                var copy = self
                copy.content.warning = wording
                return copy
            }
        }
    }

    init(size: CGSize) {
        self.size = size
    }

    init(for family: WidgetLine.Family, _ request: Request) {
        for request in request.wordings {
            let plan: WidgetPlan? = switch family {
            case .small: .small(request)
            case .medium: .medium(request)
            case .large: .large(request)
            case .rectangular: .rectangular(request)
            }
            if let plan {
                self = plan
                return
            }
        }
        self.init(size: request.size)
    }

    /// Words in one line that get smaller before their end gives way.
    static func shrunk(_ type: WidgetType, _ text: String, to room: CGFloat, least: CGFloat = 0.8) -> WidgetType {
        var type = type
        let least = max(WidgetType.smallest, type.size * least)
        while type.width(of: text) > room, type.size - 0.5 >= least { type.size -= 0.5 }
        return type
    }

    /// The place at the top. Gives back its right end.
    @discardableResult
    mutating func addPlace(
        _ text: String, x: CGFloat, y: CGFloat, type: WidgetType, room: CGFloat, ink: Ink = .sky
    ) -> CGFloat {
        let line = Line(text: text, type: Self.shrunk(type, text, to: room), ink: ink, x: x, y: y, room: room)
        lines.append(line)
        return line.frame.maxX
    }

    /// Broken lines, one under the other. Gives back their foot.
    @discardableResult
    mutating func add(_ texts: [String], x: CGFloat, y: CGFloat, type: WidgetType, ink: Ink) -> CGFloat {
        for (index, text) in texts.enumerated() {
            lines.append(Line(text: text, type: type, ink: ink, x: x, y: y + CGFloat(index) * type.line))
        }
        return y + CGFloat(texts.count) * type.line
    }

    /// The mark, and on the side given the time of an old forecast, or the word that says that the weather is made up.
    /// - Parameter room: how wide the word may be before or apart from the mark. The shortest stands in any case.
    mutating func addMark(
        _ content: WidgetContent, x: CGFloat, y: CGFloat, height: CGFloat, ink: Ink, sample: SampleWord,
        room: CGFloat = 0
    ) {
        guard content.weather != nil else { return }
        let mark = Mark(x: x, y: y, height: height, ink: ink, side: sample == .after ? .leading : .trailing)
        self.mark = mark
        let room = switch sample {
        case .after: size.width - mark.x - mark.width - 10.5
        case .below: mark.width + MarkWord.overhang
        case .before, .at: room
        }
        guard var word = content.markWord(in: room) else { return }
        // A longer hour, such as the Korean one, would leave the smallest widgets with the symbol before it.
        if sample == .after, word.width > room { word.hasClock = false }
        let type = MarkWord.type
        let middle = y + height / 2 - type.line / 2
        let line = switch sample {
        case .after:
            Line(text: word.text, type: type, ink: ink, x: mark.x + mark.width + 6 + word.lead, y: middle)
        case .before:
            Line(text: word.text, type: type, ink: ink, x: mark.x - 6, y: middle, side: .trailing)
        case .below:
            // On a lower Lock Screen the frog's eyes come up to it.
            Line(
                text: word.text, type: type, ink: ink, x: mark.x + mark.width,
                y: y + height + (ledge != nil && size.height < 76 ? -1 : 1), side: .trailing)
        case .at(let end):
            Line(text: word.text, type: type, ink: ink, x: end.x, y: end.y - type.line / 2, side: .trailing)
        }
        lines.append(line)
        if word.hasClock {
            let left = line.frame.minX - word.lead
            symbols.append(Symbol(
                name: MarkWord.clock, size: type.size, middle: CGPoint(x: left + 7, y: line.frame.midY), ink: ink))
        }
    }

    /// Where the word stands: at a side of the mark, or apart from it, given the middle of its right end.
    enum SampleWord: Equatable { case after, before, below, at(CGPoint) }

    /// An official warning, its words as they came, severity and agency under them. Gives back its foot.
    @discardableResult
    mutating func add(
        _ warning: WidgetContent.Warning, x: CGFloat, y: CGFloat, width: CGFloat, title: WidgetType,
        details: WidgetType, gap: CGFloat = 3
    ) -> CGFloat {
        titleType = title
        let icon = (title.size * 1.15).rounded()
        symbols.append(Symbol(
            name: "exclamationmark.triangle.fill", size: icon,
            middle: CGPoint(x: x + icon / 2, y: y + title.line / 2 - 0.5), ink: .onWarning))
        let indent = icon + 5
        let texts = title.lines(of: warning.title, width: width, indent: indent)
        for (index, text) in texts.enumerated() {
            lines.append(Line(
                text: text, type: title, ink: .onWarning, x: index == 0 ? x + indent : x,
                y: y + CGFloat(index) * title.line))
        }
        var foot = y + CGFloat(texts.count) * title.line + gap
        for text in [warning.severity, warning.agency] {
            // A long word reaches a hair into the margin rather than being torn.
            let widest = text.split(whereSeparator: \.isWhitespace).map { details.width(of: String($0)) }.max() ?? 0
            let room = widest > width && widest < width + 2 ? widest + 0.1 : width
            foot = add(details.lines(of: text, width: room), x: x, y: foot, type: details, ink: .onWarning)
        }
        return foot
    }

    /// High and low with their arrows. Gives back the right end.
    @discardableResult
    mutating func addRange(
        _ weather: WidgetWeather, x: CGFloat, y: CGFloat, size: CGFloat, line: CGFloat? = nil, ink: Ink,
        isStacked: Bool
    ) -> CGFloat {
        let type = WidgetType(size: size, line: line ?? (size * 1.24).rounded(), weight: .semibold, tracking: -0.02)
        let arrow = size * 0.72
        var x = x, y = y, end = x
        for (name, text) in [("arrow.up", weather.high), ("arrow.down", weather.low)] {
            guard let text else { continue }
            symbols.append(Symbol(
                name: name, size: arrow * 0.7, middle: CGPoint(x: x + arrow / 2, y: y + type.line / 2), ink: ink))
            let line = Line(text: text, type: type, ink: ink, x: x + arrow + 2, y: y)
            lines.append(line)
            end = max(end, line.frame.maxX)
            if isStacked { y += type.line } else { x = end + 8 }
        }
        return end
    }

    /// The number, or the sign in its place, as high as asked unless it would be wider than `room`.
    mutating func addNumber(_ content: WidgetContent, x: CGFloat, y: CGFloat, height: CGFloat, room: CGFloat) {
        let full: TemperatureFigure = switch content.state {
        case .weather(let weather): TemperatureFigure(weather.temperature, height: height)
        case .asleep: TemperatureFigure(sign: "Z", raised: "z", raisedSize: 0.56, height: height)
        case .noPlace: TemperatureFigure(sign: "?", raised: "°", raisedSize: TemperatureFigure.ringSize, height: height)
        }
        number = Number(figure: full.scaled(min(1, room / full.width)), x: x, y: y)
    }

    /// Makes the number smaller where the frog would hide more of it than he may.
    mutating func keepFrogOffNumber(isFlat: Bool) {
        guard let number, let frog else { return }
        let isApart = isFlat || Self.frogMayCover == 0
        guard number.x + number.figure.digits > (isApart ? frog.eyeEdge : frog.eye) - 4 else { return }
        let room = frog.rim - number.y - frog.height
        let most = isApart ? room - 4 : room / (1 - Self.frogMayCover)
        if number.figure.height > most {
            self.number?.figure = number.figure.scaled(max(0.01, most / number.figure.height))
        }
    }
}

extension WidgetContent {
    /// What stands beside the mark: of its wordings the first that is no wider than `room`, else the shortest.
    func markWord(in room: CGFloat = 0) -> WidgetPlan.MarkWord? {
        guard weather != nil else { return nil }
        let words: [WidgetPlan.MarkWord] = if let made {
            [.init(text: made.text)] + [made.clock, made.shortClock].map { .init(hasClock: true, text: $0) }
        } else if source == .sample {
            [.init(text: WidgetWords.sample)]
        } else {
            []
        }
        return words.first { $0.width <= room } ?? words.last
    }
}
