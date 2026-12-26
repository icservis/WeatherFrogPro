import SwiftUI
import WeatherFrogKit

/// The name of a section on the sheet.
struct SectionTitle: View {
    let text: Text

    var body: some View {
        text
            .font(.title.weight(.semibold))
            .tracking(-0.7)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// For something drawn in points from the left: turned round as a whole where people read from the
    /// right, and not a second time by the shapes in it.
    func drawnFromLeft() -> some View {
        environment(\.layoutDirection, .leftToRight)
            .flipsForRightToLeftLayoutDirection(true)
    }
}

/// Lines of small text as far apart as drawn. SwiftUI alone sets them 2 pt closer.
struct SmallLines<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) { content }
            .lineSpacing(2)
            .padding(.vertical, 1)
    }
}

extension WeatherSymbol {
    /// A cloud with the sun behind it is wider than all others of the same type size. The others get a
    /// larger one, so that they look alike beside each other.
    func sized(_ size: CGFloat) -> some View {
        font(.system(size: name.hasPrefix("cloud.sun") ? size : size * 1.15))
    }
}

extension DayPart {
    /// From here on the chance of rain or snow is worth a word. Below it a part counts as dry.
    var showsChance: Bool { precipitationChance >= 0.3 }
}

extension WindFrom {
    /// "Wind from the north-west", which no line may break at its hyphen.
    func line(locale: Locale) -> String {
        text(locale: locale).replacing("-", with: "\u{2011}")
    }
}

/// The quiet line over or under a value.
struct SmallLabel: ViewModifier {
    let palette: Palette

    func body(content: Content) -> some View {
        content
            .font(.subheadline)
            .tracking(-0.25)
            .foregroundStyle(Color(palette.ink2))
    }
}

/// A number with its smaller unit close behind it.
struct UnitText: View {
    let value: String
    let unit: String
    let unitFont: Font

    var body: some View {
        // Joined as attributes and not in a string, where there would be something to translate.
        Text(AttributedString(value) + sign)
    }

    private var sign: AttributedString {
        // A space that no line may break at.
        var sign = AttributedString("\u{00A0}\(unit)")
        sign.font = unitFont
        sign.tracking = -0.2
        return sign
    }
}
