import CoreText
import SwiftUI

/// One style of text in points. Widgets lay out their words by hand, so that a sentence is said in full or not
/// at all, and what is measured here is broken and drawn in the very same lines.
struct WidgetType: Sendable, Hashable {
    enum Weight: Sendable, Hashable {
        case medium, semibold, bold
    }

    var size: CGFloat
    /// Height of a line.
    var line: CGFloat
    var weight = Weight.medium
    /// Of the size.
    var tracking: CGFloat = -0.01

    /// No text gets smaller than this, except a warning that would have to be cut.
    static let smallest: CGFloat = 11

    func scaled(_ scale: CGFloat) -> WidgetType {
        var copy = self
        copy.size *= scale
        copy.line *= scale
        return copy
    }

    /// The same line with smaller letters.
    func sized(_ size: CGFloat) -> WidgetType {
        var copy = self
        copy.size = size
        return copy
    }

    var font: Font {
        let weight: Font.Weight = switch weight {
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
        return .system(size: size, weight: weight).monospacedDigit()
    }

    var kerning: CGFloat { tracking * size }

    // MARK: Measuring

    func width(of text: String) -> CGFloat {
        let line = CTLineCreateWithAttributedString(attributed(text))
        return CTLineGetTypographicBounds(line, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(line)
    }

    /// Where the ink of each letter lies, with its accent and what hangs from it, for a line drawn in the middle of
    /// `frame`.
    func letters(of text: String, in frame: CGRect) -> [CGRect] {
        let line = CTLineCreateWithAttributedString(attributed(text))
        var ascent: CGFloat = 0, descent: CGFloat = 0
        CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        let baseline = frame.midY + (ascent - descent) / 2
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        return runs.flatMap { run -> [CGRect] in
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs)
            CTRunGetPositions(run, CFRange(), &places)
            // The font of the run, which is another one for a sign the system's font does not have.
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let value = attributes[kCTFontAttributeName] else { return [] }
            let font = value as! CTFont
            var bounds = [CGRect](repeating: .zero, count: count)
            CTFontGetBoundingRectsForGlyphs(font, .horizontal, glyphs, &bounds, count)
            return zip(bounds, places).compactMap { box, place in
                box.isEmpty ? nil : CGRect(
                    x: frame.minX + place.x + box.minX, y: baseline - place.y - box.maxY, width: box.width,
                    height: box.height)
            }
        }
    }

    /// The text in lines no wider than `width`, the first shorter by `indent`. A word breaks only when it is
    /// wider than a whole line, and nothing is ever left out.
    func lines(of text: String, width: CGFloat, indent: CGFloat = 0) -> [String] {
        let greedy = broken(text, width: width, indent: indent)
        guard greedy.count > 1, let last = greedy.last, !last.contains(where: \.isWhitespace) else { return greedy }
        // One word alone at the end looks lost. Narrower lines send it company, if that adds no line and breaks
        // no word.
        func pieces(_ lines: [String]) -> [Substring] { lines.flatMap { $0.split(whereSeparator: \.isWhitespace) } }
        let whole = pieces(greedy)
        for share in stride(from: 0.95, through: 0.7, by: -0.05) {
            let other = broken(text, width: width * share, indent: indent)
            guard other.count == greedy.count else { break }
            if other.last?.contains(where: \.isWhitespace) == true, pieces(other) == whole { return other }
        }
        return greedy
    }

    /// In at most so many lines, for which the letters may get a little smaller. `nil` when even that is not enough.
    func fitted(_ text: String, width: CGFloat, most: Int, least: CGFloat) -> (texts: [String], type: WidgetType)? {
        var type = self
        while true {
            let texts = type.lines(of: text, width: width)
            if texts.count <= most { return (texts, type) }
            type.size -= 0.5
            if type.size < least { return nil }
        }
    }

    private func broken(_ text: String, width: CGFloat, indent: CGFloat) -> [String] {
        let attributed = attributed(text)
        let typesetter = CTTypesetterCreateWithAttributedString(attributed)
        let units = text as NSString
        var lines: [String] = []
        var start = 0
        while start < units.length {
            let room = max(1, width - (lines.isEmpty ? indent : 0))
            var count = max(1, CTTypesetterSuggestLineBreak(typesetter, start, room))
            var line = units.substring(with: NSRange(location: start, length: count))
            // A unit such as km/h stays whole.
            if line.last == "/", start + count < units.length,
               let space = line.lastIndex(where: \.isWhitespace), space > line.startIndex {
                line = String(line[...space])
                count = line.utf16.count
            }
            lines.append(line.trimmingCharacters(in: .whitespacesAndNewlines))
            start += count
        }
        return lines
    }

    private func attributed(_ text: String) -> CFAttributedString {
        let attributes: [CFString: Any] = [kCTFontAttributeName: platformFont, kCTKernAttributeName: kerning]
        return CFAttributedStringCreate(nil, text as CFString, attributes as CFDictionary)
    }

    private var platformFont: DigitFont.Platform {
        let weight: DigitFont.Platform.Weight = switch weight {
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        }
        return DigitFont.of(size: size, weight: weight)
    }
}

extension DynamicTypeSize {
    /// How much larger than drawn, as the system's body text grows. Smaller settings keep the drawn sizes, which
    /// start at 11 points.
    var widgetScale: CGFloat {
        switch self {
        case .xSmall, .small, .medium, .large: 1
        case .xLarge: 19 / 17
        case .xxLarge: 21 / 17
        case .xxxLarge: 23 / 17
        case .accessibility1: 28 / 17
        case .accessibility2: 33 / 17
        case .accessibility3: 40 / 17
        case .accessibility4: 47 / 17
        case .accessibility5: 53 / 17
        @unknown default: 1
        }
    }
}
