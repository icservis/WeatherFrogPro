import CoreText
import SwiftUI
import Synchronization

/// The outline of the big temperature: rounded digits at their natural width, a small ring that hangs
/// from the cap line and a short minus.
///
/// `y` grows downwards from the cap line, `height` is the baseline, and the first ink stands at `x` 0.
struct TemperatureFigure: Sendable, Equatable {
    /// The digits, a minus included, and the ring apart from them, because it grows on the way up.
    private(set) var outline: Path
    private(set) var ring = Path()
    private(set) var height: CGFloat
    /// Of all the ink.
    private(set) var width: CGFloat
    /// Right end of the digits, a minus included.
    private(set) var digits: CGFloat
    /// Without a temperature there is no ring, only the place where it would hang.
    private(set) var degree: CGRect
    /// The signs themselves, the same at every size.
    let signs: String

    /// Size of the ring, of the size of the digits, beside the big number and beside the docked one.
    static let ringSize: CGFloat = 0.42
    static let dockedRing: CGFloat = 0.7

    /// Of all from 0 to 39 degrees the widest with its ring, and the one with the widest digits.
    private static let widestUsual = ["30°", "34°"]
    private static let weight: CGFloat = 560
    private static let ringWeight: CGFloat = 640
    private static let minusSize: CGFloat = 0.62
    // Both as a share of the type size.
    private static let tracking: CGFloat = -0.045
    private static let capHeight: CGFloat = 0.705

    /// - Parameter text: a finished temperature such as "−14°", or `nil` when none is known.
    init(_ text: String?, height: CGFloat) {
        let size = height / Self.capHeight
        let text = text ?? ""
        let number = text.compactMap(\.wholeNumberValue).map(String.init).joined()
        let isBelowZero = text.contains { "-\u{2212}".contains($0) }
        signs = (isBelowZero ? "\u{2212}" : "") + number
        var pen = Pen(baseline: height)

        if number.isEmpty {
            // The stroke of the digits' own weight.
            let dash = Self.font(size, weight: Self.weight)
            pen.write("\u{2212}", dash, raised: height * 0.47 - Pen.ink("\u{2212}", dash).midY)
        } else if isBelowZero {
            // Smaller but bolder, so that its stroke stays as thick.
            let minus = Self.font(size * Self.minusSize, weight: min(1000, Self.weight / Self.minusSize))
            pen.write(
                "\u{2212}", minus, raised: height * 0.47 - Pen.ink("\u{2212}", minus).midY, tracking: -0.02 * size)
        }
        pen.write(number, Self.font(size, weight: Self.weight), tracking: Self.tracking * size)

        let own = pen.path.boundingBoxOfPath
        let edge = CGAffineTransform(translationX: -own.minX, y: 0)
        outline = Path(pen.path).applying(edge)
        self.height = height
        digits = own.width

        let small = Self.font(size * Self.ringSize, weight: Self.ringWeight)
        let ink = Pen.ink("°", small)
        let left = pen.x + 0.045 * Self.ringSize * size
        degree = CGRect(x: left + ink.minX - own.minX, y: 0, width: ink.width, height: ink.height)
        if number.isEmpty {
            degree.size = .zero
            width = digits
        } else {
            var pen = Pen(baseline: height, x: left)
            pen.write("°", small, raised: height - ink.maxY)
            ring = Path(pen.path).applying(edge)
            width = degree.maxX
        }
    }

    /// A sign that stands where no temperature is known, such as "?" or "Z", with a small one beside it that
    /// hangs from the cap line in the place of the ring.
    init(sign: String, raised: String, raisedSize: CGFloat, height: CGFloat) {
        signs = sign + raised
        let size = height / Self.capHeight
        var pen = Pen(baseline: height)
        pen.write(sign, Self.font(size, weight: Self.weight), tracking: Self.tracking * size)
        let own = pen.path.boundingBoxOfPath
        let edge = CGAffineTransform(translationX: -own.minX, y: 0)
        outline = Path(pen.path).applying(edge)
        self.height = height
        digits = own.width

        let small = Self.font(size * raisedSize, weight: raised == "°" ? Self.ringWeight : Self.weight)
        let ink = Pen.ink(raised, small)
        let left = pen.x + 0.045 * raisedSize * size
        degree = CGRect(x: left + ink.minX - own.minX, y: 0, width: ink.width, height: ink.height)
        pen = Pen(baseline: height, x: left)
        pen.write(raised, small, raised: height - ink.maxY)
        ring = Path(pen.path).applying(edge)
        width = degree.maxX
    }

    /// As high as asked. Lower only when the line cannot hold the number with its ring, or the digits
    /// with what stands `beside` them. All from 0 to 39 degrees are as high as the widest of them, and
    /// none is higher.
    static func fitting(_ text: String?, height: CGFloat, line: CGFloat, beside: CGFloat) -> TemperatureFigure {
        func share(_ figure: TemperatureFigure) -> CGFloat {
            max(0, min(1, line / figure.width, (line - beside) / figure.digits))
        }
        let figure = TemperatureFigure(text, height: height)
        let usual = widestUsual.map { share(TemperatureFigure($0, height: height)) }
        return figure.scaled(usual.reduce(share(figure), min))
    }

    /// Where the minus, each digit and the ring stand.
    var parts: [CGRect] {
        [outline, ring].flatMap { $0.cgPath.componentsSeparated() }.map(\.boundingBoxOfPath).filter { !$0.isEmpty }
    }

    /// The same shape at another size. Set anew, the system would space a small one wider.
    func scaled(_ scale: CGFloat) -> TemperatureFigure {
        let transform = CGAffineTransform(scaleX: scale, y: scale)
        var copy = self
        copy.outline = outline.applying(transform)
        copy.ring = ring.applying(transform)
        copy.height *= scale
        copy.width *= scale
        copy.digits *= scale
        copy.degree = degree.applying(transform)
        return copy
    }

    private static let rounded = Mutex<DigitFont.Platform?>(nil)

    /// The rounded design, from which every size is made. It is kept: a font that several threads make and let go at
    /// the same moment now and then does not come. Then it is asked for again, and the plain one is never kept.
    private static func roundedFont() -> DigitFont.Platform {
        let size: CGFloat = 100
        return rounded.withLock { rounded in
            for _ in 0..<5 where rounded == nil {
                let descriptor = DigitFont.Platform.systemFont(ofSize: size).fontDescriptor.withDesign(.rounded)
                #if os(macOS)
                rounded = descriptor.flatMap { NSFont(descriptor: $0, size: size) }
                #else
                rounded = descriptor.map { UIFont(descriptor: $0, size: size) }
                #endif
            }
            return rounded ?? .systemFont(ofSize: size)
        }
    }

    private static func font(_ size: CGFloat, weight: CGFloat) -> CTFont {
        // The axis "wght", to reach weights between the named ones.
        let variation = [kCTFontVariationAttribute: [0x7767_6874: weight]] as CFDictionary
        return CTFontCreateWithFontDescriptor(
            CTFontDescriptorCreateCopyWithAttributes(CTFontCopyFontDescriptor(roundedFont() as CTFont), variation),
            size, nil)
    }
}

/// Sets signs one after the other into a path.
private struct Pen {
    let path = CGMutablePath()
    let baseline: CGFloat
    var x: CGFloat

    init(baseline: CGFloat, x: CGFloat = 0) {
        self.baseline = baseline
        self.x = x
    }

    mutating func write(_ text: String, _ font: CTFont, raised: CGFloat = 0, tracking: CGFloat = 0) {
        let (glyphs, advances) = Self.glyphs(text, font)
        for (glyph, advance) in zip(glyphs, advances) {
            if let outline = CTFontCreatePathForGlyph(font, glyph, nil) {
                let place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: x, ty: baseline - raised)
                path.addPath(outline, transform: place)
            }
            x += advance.width + tracking
        }
    }

    /// The ink of one sign, upwards from its baseline.
    static func ink(_ sign: String, _ font: CTFont) -> CGRect {
        CTFontCreatePathForGlyph(font, glyphs(sign, font).0[0], nil)?.boundingBoxOfPath ?? .zero
    }

    private static func glyphs(_ text: String, _ font: CTFont) -> ([CGGlyph], [CGSize]) {
        let units = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: units.count)
        var advances = [CGSize](repeating: .zero, count: units.count)
        CTFontGetGlyphsForCharacters(font, units, &glyphs, units.count)
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, units.count)
        return (glyphs, advances)
    }
}

/// The big number and the small one that takes over from it in the pinned header.
struct TemperatureFigures: Sendable, Equatable {
    let big: TemperatureFigure
    let docked: TemperatureFigure

    init(_ text: String?, height: CGFloat, line: CGFloat, beside: CGFloat) {
        big = .fitting(text, height: height, line: line, beside: beside)
        // Twice the size it ends at, so that it stays sharp while it still shrinks.
        docked = big.scaled(2 * Stage.dockedHeight / big.height)
    }
}

/// Keeps the last outlines, so that they are built once for a value and a size and not on every
/// body call. Nothing observes it.
@MainActor
final class TemperatureFigureCache {
    private struct Request: Equatable {
        var text: String?
        var height, line, beside: CGFloat
    }

    typealias Build = @MainActor (String?, CGFloat, CGFloat, CGFloat) -> TemperatureFigures

    private let build: Build
    private var last: (request: Request, figures: TemperatureFigures)?

    init(build: @escaping Build = { TemperatureFigures($0, height: $1, line: $2, beside: $3) }) {
        self.build = build
    }

    func figures(_ text: String?, height: CGFloat, line: CGFloat, beside: CGFloat) -> TemperatureFigures {
        let request = Request(text: text, height: height, line: line, beside: beside)
        if let last, last.request == request { return last.figures }
        let figures = build(text, height, line, beside)
        last = (request, figures)
        return figures
    }
}
