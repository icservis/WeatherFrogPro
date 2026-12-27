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
        lines.map(\.frame) + (mark.map { [CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height)] } ?? [])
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

    /// The mark, and in builds with sample weather the word that says so, on the side given.
    mutating func addMark(
        _ content: WidgetContent, x: CGFloat, y: CGFloat, height: CGFloat, ink: Ink, sample: SampleWord
    ) {
        guard content.weather != nil else { return }
        let mark = Mark(x: x, y: y, height: height, ink: ink, side: sample == .after ? .leading : .trailing)
        self.mark = mark
        guard content.source == .sample else { return }
        let type = WidgetType(size: 11, line: 13, weight: .semibold, tracking: 0)
        let middle = y + height / 2 - type.line / 2
        switch sample {
        case .after:
            lines.append(Line(text: WidgetWords.sample, type: type, ink: ink, x: mark.x + mark.width + 6, y: middle))
        case .before:
            lines.append(Line(
                text: WidgetWords.sample, type: type, ink: ink, x: mark.x - 6, y: middle, side: .trailing))
        case .below:
            // On a lower Lock Screen the frog's eyes come up to it.
            let gap: CGFloat = ledge != nil && size.height < 76 ? -1 : 1
            lines.append(Line(
                text: WidgetWords.sample, type: type, ink: ink, x: mark.x + mark.width, y: y + height + gap,
                side: .trailing))
        case .at(let end):
            lines.append(Line(
                text: WidgetWords.sample, type: type, ink: ink, x: end.x, y: end.y - type.line / 2, side: .trailing))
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
