import SwiftUI
import WeatherFrogKit

/// The buttons that float over the foot of the page.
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
        var button = CGSize(width: 66, height: 50)
        /// Around the buttons, less than nothing where they can be pressed further than they are drawn.
        var sides: CGFloat = 4
        var ends: CGFloat = 4
        var symbol: CGFloat = 17
    }

    let items: [Item]
    let palette: Palette
    var size = Size()
    /// It floats over the sky and not over paper.
    var isOnSky = false
    /// Otherwise that of the words around it.
    var ink: LinearColor?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if isOnSky {
            let isClear = !reduceTransparency && palette.outline == nil
            buttons
                .foregroundStyle(Color(ink ?? palette.inkOnSky(isClear: isClear)))
                .modifier(SkyGlass(palette: palette, shape: .capsule, isOnSky: true))
        } else {
            buttons
                .foregroundStyle(Color(ink ?? palette.ink))
                .modifier(CapsuleGround(palette: palette))
        }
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

private struct CapsuleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(isEnabled ? configuration.isPressed ? 0.5 : 1 : 0.35)
    }
}

/// Glass from iOS 26 and macOS 26 on, a material with a lit edge before, plain paper for those who
/// want nothing to shine through.
private struct CapsuleGround: ViewModifier {
    let palette: Palette

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color(palette.paper), in: .capsule)
                .overlay { edge(palette.outline ?? palette.ink2) }
                .shadow(color: .black.opacity(0.14), radius: 14, y: 9)
        } else if #available(iOS 26, macOS 26, *) {
            // On plain paper glass has nothing to bend and almost vanishes. A tint and a shadow bring it back.
            content
                .glassEffect(.regular.tint(.white.opacity(palette.isDark ? 0.10 : 0.55)).interactive(), in: .capsule)
                .overlay { palette.outline.map(edge) }
                .shadow(color: .black.opacity(0.14), radius: 14, y: 9)
        } else {
            content
                .background(.regularMaterial, in: .capsule)
                .overlay { litEdge }
                .overlay { Capsule().stroke(.black.opacity(0.08), lineWidth: 0.5).allowsHitTesting(false) }
                .overlay { palette.outline.map(edge) }
                .shadow(color: .black.opacity(0.16), radius: 15, y: 10)
                .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
        }
    }

    private func edge(_ color: LinearColor) -> some View {
        Capsule().strokeBorder(Color(color), lineWidth: 1.5).allowsHitTesting(false)
    }

    private var litEdge: some View {
        let light = [Color.white.opacity(palette.isDark ? 0.3 : 0.95), .white.opacity(palette.isDark ? 0.06 : 0.4)]
        return Capsule()
            .strokeBorder(LinearGradient(colors: light, startPoint: .top, endPoint: .bottom), lineWidth: 1)
            .allowsHitTesting(false)
    }
}
