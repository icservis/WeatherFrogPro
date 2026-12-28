import SwiftUI
import WeatherFrogKit

/// The one field for words, 54 high, on `well`. In a row of a wide window it is 44 high. They are names, which the
/// system would take for mistakes.
struct SheetField: View {
    let prompt: Text
    @Binding var text: String
    /// Before the words, such as the glass of a search.
    var symbol: String?
    let palette: Palette
    var isLow = false

    @ScaledMetric(relativeTo: .title3) private var size = 19

    var body: some View {
        HStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(Color(palette.ink2))
                    .accessibilityHidden(true)
            }
            TextField(text: $text, prompt: prompt.foregroundStyle(Color(palette.ink2))) { prompt }
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .accessibilityLabel(prompt)
                .foregroundStyle(Color(palette.ink))
        }
        .font(isLow ? .wide(.body) : .system(size: size))
        .padding(.horizontal, 18)
        .padding(.vertical, isLow ? 4 : 8)
        .frame(minHeight: isLow ? 44 : 54)
        .modifier(Well(corner: isLow ? 22 : 27, palette: palette))
    }
}

/// The wide button, 56 high, on `well`. Its label is a `Label` with a symbol, or a `Text`.
struct WideButtonStyle: ButtonStyle {
    let palette: Palette

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(SheetLabelStyle(size: 19, weight: .semibold, symbol: palette.blue))
            .multilineTextAlignment(.center)
            .foregroundStyle(Color(palette.ink))
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56)
            .modifier(Well(corner: 28, palette: palette))
            .contentShape(.rect(cornerRadius: 28))
            .opacity(isEnabled ? configuration.isPressed ? 0.5 : 1 : 0.5)
    }
}

/// A row, 52 high, from edge to edge of what it lies in. With a `Label` it has its symbol in blue before 19 pt
/// words, with a `Text` 17 pt words. For buttons and links.
struct RowButtonStyle: ButtonStyle {
    let palette: Palette
    /// The symbol at the end: `chevron.forward` for a page behind the row, `arrow.up.right` for a way out.
    var trailing: String?

    @ScaledMetric(relativeTo: .subheadline) private var trailingSize = 10
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
                .labelStyle(SheetLabelStyle(
                    size: 19, weight: .medium, symbol: isEnabled ? palette.blue : palette.ink2))
                .font(.body.weight(.medium))
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if let trailing {
                Image(systemName: trailing)
                    .font(.system(size: trailingSize, weight: .semibold))
                    .foregroundStyle(Color(palette.ink2))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color(isEnabled ? palette.ink : palette.ink2))
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .contentShape(.rect)
        .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

private struct SheetLabelStyle: LabelStyle {
    let weight: Font.Weight
    let symbol: LinearColor

    @ScaledMetric private var size: CGFloat

    init(size: CGFloat, weight: Font.Weight, symbol: LinearColor) {
        self.weight = weight
        self.symbol = symbol
        _size = ScaledMetric(wrappedValue: size, relativeTo: .title3)
    }

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon.foregroundStyle(Color(symbol))
            configuration.title
        }
        .font(.system(size: size, weight: weight))
    }
}

/// The ground of fields, wide buttons and chosen tiles, with a line around it for more contrast.
struct Well: ViewModifier {
    let corner: CGFloat
    let palette: Palette

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner)
        content
            .background(Color(palette.well).opacity(palette.wellOpacity), in: shape)
            .overlay {
                if let outline = palette.outline {
                    shape.strokeBorder(Color(outline), lineWidth: 1.5).allowsHitTesting(false)
                }
            }
    }
}
