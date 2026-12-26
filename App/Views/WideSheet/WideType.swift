import SwiftUI

/// The sizes of the texts on the sheet of a wide window. They are measured before they are drawn, and the text styles
/// of the Mac are smaller than what is drawn here.
struct WideType: Sendable, Hashable {
    /// Text size over the usual one.
    let scale: CGFloat

    /// One way of writing, the same for measuring and for drawing.
    struct Style: Sendable, Hashable {
        var size: CGFloat
        /// Height of a line.
        var line: CGFloat
        var weight = GraphFont.Weight.regular
        var tracking: CGFloat = 0

        var graph: GraphFont { GraphFont(size: size, weight: weight, tracking: tracking) }
        var font: Font { graph.font }
        func width(_ text: String) -> CGFloat { graph.width(text) }
    }

    var body: Style { style(15, 20, tracking: -0.15) }
    var strong: Style { style(15, 20, .semibold, tracking: -0.15) }
    var small: Style { style(13, 16, .medium) }
    var smallStrong: Style { style(13, 16, .semibold) }
    var name: Style { style(17, 22, .semibold, tracking: -0.255) }
    /// Days and parts of the day under the hours.
    var hourWord: Style { style(15, 20, tracking: -0.255) }
    var strongHourWord: Style { style(15, 20, .semibold, tracking: -0.255) }
    var figure: Style { style(19, 22, .semibold, tracking: -0.38) }

    private func style(
        _ size: CGFloat, _ line: CGFloat, _ weight: GraphFont.Weight = .regular, tracking: CGFloat = 0
    ) -> Style {
        Style(size: size * scale, line: line * scale, weight: weight, tracking: tracking * scale)
    }
}

/// Some words of which a part speaks louder.
struct Phrase: Sendable, Hashable {
    let text: String
    var strong: [String] = []
    /// For VoiceOver, where units are said in full.
    var spoken: String?

    func width(_ type: WideType) -> CGFloat {
        runs.reduce(0) { $0 + ($1.isStrong ? type.strong : type.body).width($1.text) }
    }

    /// How many lines the words take. A line breaks only at a space.
    func lines(_ type: WideType, width: CGFloat) -> Int {
        // Every word with the space behind it, a loud one measured as loud.
        var lines = 1
        var line: CGFloat = 0
        for run in runs {
            let style = run.isStrong ? type.strong : type.body
            for (index, word) in run.text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
                if index > 0 { line += style.width(" ") }
                let own = style.width(String(word))
                if line > 0, line + own > width {
                    lines += 1
                    line = 0
                }
                line += own
            }
        }
        return lines
    }

    func attributed(_ type: WideType, strong color: Color) -> AttributedString {
        runs.reduce(into: AttributedString()) { whole, run in
            var piece = AttributedString(run.text)
            if run.isStrong {
                piece.font = type.strong.font
                piece.foregroundColor = color
            }
            whole += piece
        }
    }

    private var runs: [(text: String, isStrong: Bool)] {
        var runs: [(String, Bool)] = []
        var rest = text[...]
        for value in strong {
            guard let range = rest.range(of: value) else { continue }
            if range.lowerBound > rest.startIndex { runs.append((String(rest[..<range.lowerBound]), false)) }
            runs.append((value, true))
            rest = rest[range.upperBound...]
        }
        if !rest.isEmpty { runs.append((String(rest), false)) }
        return runs
    }
}
