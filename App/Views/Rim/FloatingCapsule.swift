import SwiftUI
import WeatherFrogKit

/// The buttons that float over the sky of a wide window.
struct FloatingCapsule: View {
    struct Item: Identifiable {
        let title: Text
        let symbol: String
        /// Otherwise it stands there pale, until there is something behind it.
        var isEnabled = true
        let action: () -> Void

        var id: String { symbol }
    }

    /// How large it is and how far its buttons can be pressed.
    struct Size {
        var button: CGSize
        /// Around the buttons, less than nothing where they can be pressed further than they are drawn.
        var sides: CGFloat
        var ends: CGFloat
        var symbol: CGFloat
    }

    let items: [Item]
    let palette: Palette
    let size: Size
    /// Otherwise that of the words around it.
    var ink: LinearColor?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let isClear = !reduceTransparency && palette.outline == nil
        buttons
            .foregroundStyle(Color(ink ?? palette.inkOnSky(isClear: isClear)))
            .modifier(SkyGlass(palette: palette, shape: .capsule, isOnSky: true))
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            ForEach(items) { CapsuleButton(item: $0, size: size) }
        }
        .padding(.vertical, size.sides)
        .padding(.horizontal, size.ends)
    }
}

private struct CapsuleButton: View {
    let item: FloatingCapsule.Item
    let size: FloatingCapsule.Size

    var body: some View {
        Button(action: item.action) {
            label
                .labelStyle(.iconOnly)
                // Does not grow with the text. A long press shows it large instead.
                .font(.system(size: size.symbol, weight: .semibold))
                .frame(width: size.button.width, height: size.button.height)
                .contentShape(.rect)
        }
        .buttonStyle(CapsuleButtonStyle())
        #if os(iOS)
        .largeSign(label, action: item.action)
        #endif
        .disabled(!item.isEnabled)
        #if os(macOS)
        .help(item.title)
        #endif
    }

    private var label: some View {
        Label { item.title } icon: { Image(systemName: item.symbol) }
    }
}

struct CapsuleButtonStyle: ButtonStyle {
    /// How much of a button is seen that cannot be pressed.
    var asleep = 0.35

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(isEnabled ? configuration.isPressed ? 0.5 : 1 : asleep)
    }
}
