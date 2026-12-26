import CoreGraphics

/// How wide and how high the words of all days are. The form is chosen once for all of them, or they would jump about
/// while one day is looked at after the other.
struct DayWidths: Sendable, Hashable {
    fileprivate let days: [DayWords]
    fileprivate let type: WideType

    init(_ days: [DayWords], type: WideType) {
        self.days = days
        self.type = type
    }

    /// Between the parts of a day beside each other, and between facts on one line.
    static let factGap: CGFloat = 16

    /// The widest head in single lines with the parts of the day beside each other.
    fileprivate func head(hasSymbols: Bool, gap: CGFloat) -> CGFloat {
        days.map { day in
            max(day.head.map { $0.width(type) }.max() ?? 0, parts(day, hasSymbols: hasSymbols, gap: gap))
        }.max() ?? 0
    }

    fileprivate var facts: CGFloat { days.flatMap(\.facts).map { $0.width(type) }.max() ?? 0 }

    fileprivate func widestParts(gap: CGFloat) -> CGFloat {
        days.map { parts($0, hasSymbols: true, gap: gap) }.max() ?? 0
    }

    fileprivate func parts(_ day: DayWords, hasSymbols: Bool, gap: CGFloat) -> CGFloat {
        partWidths(day, hasSymbols: hasSymbols).reduce(-gap) { $0 + $1 + gap }
    }

    /// What the symbol of a part takes. It is wider with the sun or the moon behind the cloud.
    static func symbolWidth(_ name: String, _ type: WideType) -> CGFloat {
        (name.hasPrefix("cloud.sun") || name.hasPrefix("cloud.moon") ? 24 : 19) * type.scale
    }

    private func partWidths(_ day: DayWords, hasSymbols: Bool) -> [CGFloat] {
        day.parts.map { part in
            let symbol = hasSymbols ? 4 * type.scale + Self.symbolWidth(part.symbolName, type) : 0
            return max(
                type.body.width(part.name), type.name.width(part.temperature) + symbol,
                part.chance.map { type.smallStrong.width($0) } ?? 0)
        }
    }

    /// The height of the head, then of the parts, with the air over them.
    fileprivate func headHeight(
        _ day: DayWords, width: CGFloat?, hasSymbols: Bool, gap: CGFloat, air: CGFloat
    ) -> CGFloat {
        let lines = day.head.map { phrase in width.map { phrase.lines(type, width: $0) } ?? 1 }.reduce(0, +)
        guard !day.parts.isEmpty else { return CGFloat(lines) * type.body.line }
        let rows = width.map { Flow.rows(partWidths(day, hasSymbols: hasSymbols), gap: gap, width: $0).count } ?? 1
        let own = type.body.line + type.name.line
            + (day.parts.contains { $0.chance != nil } ? type.smallStrong.line : 0)
        return CGFloat(lines) * type.body.line + air + CGFloat(rows) * own
    }

    fileprivate func factsHeight(_ day: DayWords, width: CGFloat, air: CGFloat) -> CGFloat {
        guard !day.shortFacts.isEmpty else { return 0 }
        let rows = Flow.rows(day.shortFacts.map { $0.width(type) }, gap: Self.factGap, width: width)
        let lines = rows.reduce(0) { lines, row in
            lines + (row.map { day.shortFacts[$0].lines(type, width: width) }.max() ?? 1)
        }
        return air + CGFloat(lines) * type.body.line
    }
}

/// Where the words of an opened day go.
struct DayForm: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        /// Beside each other in the day's own grown column: its words left, sun and wind right, the river under both.
        case side
        /// Where the values were. The column keeps its width.
        case place
        /// One block over the river.
        case over
    }

    let kind: Kind
    /// The parts of the day keep their symbols.
    let hasSymbols: Bool
    /// Between those parts.
    let gap: CGFloat
    /// Width of the days that stay closed.
    let closed: CGFloat
    /// Width of the open one, and of the words without it. In single lines the words are as wide as they are.
    let open: CGFloat
    let words: CGFloat
    /// Height of the highest words in the place of the values.
    let tallest: CGFloat

    /// Over the parts and over the facts.
    var air: CGFloat { kind == .place ? 5 : 8 }

    /// Where the river begins under a day that is closed.
    static func closedTop(_ text: CGFloat) -> CGFloat { 110 * text }

    /// The least room the words of an opened day find beside its own column.
    private static let leastWords: CGFloat = 236
    private static let leastColumn: CGFloat = 45
    private static let leastPlace: CGFloat = 228

    private let widths: DayWidths
    private let hasFold: Bool
    private let isAside: Bool

    /// - Parameters:
    ///   - total: what the ten days may take while one is open.
    ///   - column: width of a day while none is open.
    ///   - values: width of the column of the values.
    ///   - isAside: that column reaches down to the foot of the page.
    init(
        _ widths: DayWidths, total: CGFloat, column: CGFloat, values: CGFloat, isAside: Bool, hasFold: Bool,
        text: CGFloat = 1
    ) {
        self.widths = widths
        self.hasFold = hasFold
        self.isAside = isAside

        if !hasFold {
            for hasSymbols in [true, false] {
                let need = (8 + widths.head(hasSymbols: hasSymbols, gap: 14) + 20 + widths.facts + 8).rounded(.up)
                guard total - 460 >= need else { continue }
                kind = .side
                self.hasSymbols = hasSymbols
                gap = 14
                closed = min(column, ((total - need) / 10).rounded(.down))
                open = total - 9 * closed
                words = open - closed - 16
                tallest = 0
                return
            }
        }
        if isAside || hasFold, values >= Self.leastPlace {
            let hasSymbols = widths.widestParts(gap: DayWidths.factGap) <= values
            kind = .place
            self.hasSymbols = hasSymbols
            gap = 16
            (closed, open) = (column, column)
            words = values
            tallest = widths.days.map {
                widths.headHeight($0, width: values, hasSymbols: hasSymbols, gap: 16, air: 5)
                    + widths.factsHeight($0, width: values, air: 5)
            }.max() ?? 0
            return
        }
        kind = .over
        closed = clamp(((total - 14 - Self.leastWords) / 10).rounded(.down), Self.leastColumn, column)
        open = total - 9 * closed
        words = (total - 10 * closed - 14).rounded(.down)
        gap = 12
        hasSymbols = widths.widestParts(gap: 12) <= words
        tallest = 0
    }

    /// Where the river begins while a day is open.
    func riverTop(_ day: DayWords) -> CGFloat {
        let text = widths.type.scale
        let least = Self.closedTop(text)
        switch kind {
        case .side:
            let head = widths.headHeight(day, width: nil, hasSymbols: hasSymbols, gap: gap, air: air)
            return max(least + 6, head + 10, CGFloat(day.facts.count) * widths.type.body.line + 10)
        case .place:
            return isAside ? least : max(least, height(day) - 128)
        case .over:
            return max(least, height(day) + 12)
        }
    }

    private func height(_ day: DayWords) -> CGFloat {
        widths.headHeight(day, width: words, hasSymbols: hasSymbols, gap: gap, air: air)
            + widths.factsHeight(day, width: words, air: air)
    }
}

/// Things of different width that follow each other, line after line.
enum Flow {
    static func rows(_ widths: [CGFloat], gap: CGFloat, width: CGFloat) -> [[Int]] {
        var rows: [[Int]] = []
        var end: CGFloat = 0
        for (index, own) in widths.enumerated() {
            if !rows.isEmpty, end + gap + own <= width {
                rows[rows.count - 1].append(index)
                end += gap + own
            } else {
                rows.append([index])
                end = own
            }
        }
        return rows
    }
}
