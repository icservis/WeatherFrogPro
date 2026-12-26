import CoreGraphics

/// How the warnings of a wide window lie beside each other. Their height decides where the rim is, so it is worked
/// out before they are drawn.
struct WarningColumns: Sendable, Hashable {
    /// How many stand beside each other, and how wide each is.
    let count: Int
    let column: CGFloat
    let top, bottom, side: CGFloat
    /// Height of all of them, with the foot that the paper lies over.
    let height: CGFloat
    /// The first title reaches as far as the frog's hands.
    let isUnderHands: Bool

    static let gap = CGSize(width: 32, height: 16)
    /// Between the lines of a title and what follows it.
    static let titleAir: CGFloat = 3
    /// Between the region, how severe it is, the agency and the link.
    static let wordGap: CGFloat = 16
    /// For the usual text size. It grows with the text, or a word would not fit on a line.
    private static let leastColumn: CGFloat = 330

    /// The words of one warning.
    struct Words: Sendable, Hashable {
        let title: String
        /// Region, severity, agency and the link.
        let rest: [String]
    }

    /// - Parameters:
    ///   - hands: from the left to the right hand of the frog, who holds the edge over the first words.
    ///   - hasLabel: the edge has a label at its left.
    init(
        _ warnings: [Words], page: CGFloat, margin: CGFloat, isNarrow: Bool, hands: ClosedRange<CGFloat>? = nil,
        hasLabel: Bool = false, type: WideType
    ) {
        let least = Self.leastColumn * max(1, type.scale)
        let count = min(
            max(1, Int((page - 2 * margin + Self.gap.width) / (least + Self.gap.width))), max(1, warnings.count))
        let column = (page - 2 * margin - CGFloat(count - 1) * Self.gap.width) / CGFloat(count)
        (self.count, self.column) = (count, column)
        side = margin
        bottom = isNarrow ? 54 : 58

        let sizes = warnings.enumerated().map { index, words in
            Self.size(words, isFirst: index == 0, width: column, type: type)
        }
        // With one warning only its title can reach the hands.
        isUnderHands = hands.map { margin < $0.upperBound && margin + (sizes.first?.width ?? 0) > $0.lowerBound }
            ?? false
        top = hasLabel ? 34 : count > 1 || isUnderHands ? 28 : isNarrow ? 15 : 18
        let rows = stride(from: 0, to: sizes.count, by: count).map { start in
            sizes[start..<min(start + count, sizes.count)].map(\.height).max() ?? 0
        }
        height = top + rows.reduce(0, +) + CGFloat(max(0, rows.count - 1)) * Self.gap.height + bottom
    }

    /// What of it is in sight over the paper.
    var visible: CGFloat { height - Stage.corner }

    static func title(isFirst: Bool, _ type: WideType) -> WideType.Style {
        let scale = type.scale
        return isFirst
            ? WideType.Style(size: 22 * scale, line: 28 * scale, weight: .bold, tracking: -0.44 * scale)
            : WideType.Style(size: 17 * scale, line: 22 * scale, weight: .semibold, tracking: -0.34 * scale)
    }

    /// The sign before a title: its size, and the width it takes with the air behind it.
    static func sign(isFirst: Bool, _ type: WideType) -> (size: CGFloat, width: CGFloat) {
        isFirst ? (20 * type.scale, 33 * type.scale) : (16 * type.scale, 28 * type.scale)
    }

    static func rest(_ type: WideType) -> WideType.Style {
        WideType.Style(size: 15 * type.scale, line: 20 * type.scale, weight: .medium, tracking: -0.255 * type.scale)
    }

    private static func size(_ words: Words, isFirst: Bool, width: CGFloat, type: WideType) -> CGSize {
        let title = title(isFirst: isFirst, type)
        let sign = sign(isFirst: isFirst, type).width
        let lines = title.graph.lines(words.title, width: width - sign)
        let rest = rest(type)
        let widths = words.rest.map { rest.width($0) + 1 }
        let rows = Flow.rows(widths, gap: wordGap, width: width).map { row in
            row.map { rest.graph.lines(words.rest[$0], width: width) }.max() ?? 1
        }.reduce(0, +)
        return CGSize(
            width: min(width, sign + title.width(words.title)),
            height: CGFloat(lines) * title.line + titleAir + CGFloat(rows) * rest.line)
    }
}
