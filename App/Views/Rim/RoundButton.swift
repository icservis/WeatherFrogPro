import SwiftUI
import WeatherFrogKit

/// The round glass button of 44 points: close, back, settings.
struct RoundButton: View {
    let title: Text
    let symbol: String
    /// Does not grow with the text. A long press shows it large instead.
    var symbolSize: CGFloat = 13
    let palette: Palette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .labelStyle(.iconOnly)
                .font(.system(size: symbolSize, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color(palette.ink))
        .modifier(RoundGround(palette: palette))
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { label }
        #else
        .help(title)
        #endif
    }

    private var label: some View {
        Label { title } icon: { Image(systemName: symbol) }
    }
}

/// The cross that closes a page. Escape does the same.
struct CloseButton: View {
    let palette: Palette
    let action: () -> Void

    var body: some View {
        RoundButton(
            title: Text("Close", comment: "Spoken for the cross that closes a page."), symbol: "xmark",
            palette: palette, action: action)
            .keyboardShortcut(.cancelAction)
    }
}

/// Clear glass, through which the sky still shows. The glass of `FloatingCapsule` is made for paper and
/// would be a white disc here, or in the dark not enough ground for a light cross on a hot sky.
private struct RoundGround: ViewModifier {
    let palette: Palette

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        Group {
            if reduceTransparency || palette.outline != nil {
                content.background(Color(palette.paper), in: .circle)
            } else if #available(iOS 26, macOS 26, *) {
                content.glassEffect(.clear.tint(tint).interactive(), in: .circle)
            } else {
                content
                    .background(tint, in: .circle)
                    .background(.ultraThinMaterial, in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(palette.isDark ? 0.2 : 0.6), lineWidth: 1) }
            }
        }
        .overlay {
            if let outline = palette.outline {
                Circle().strokeBorder(Color(outline), lineWidth: 1.5).allowsHitTesting(false)
            }
        }
        .shadow(color: .black.opacity(0.14), radius: 14, y: 9)
    }

    private var tint: Color {
        palette.isDark ? Color(LinearColor(hex: 0x465260)).opacity(0.5) : .white.opacity(0.36)
    }
}
