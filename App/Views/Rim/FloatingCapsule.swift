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

    let items: [Item]
    let palette: Palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { CapsuleButton(item: $0) }
        }
        .padding(4)
        .foregroundStyle(Color(palette.ink))
        .modifier(CapsuleGround(palette: palette))
    }
}

private struct CapsuleButton: View {
    let item: FloatingCapsule.Item

    var body: some View {
        Button(action: item.action) {
            label
                .labelStyle(.iconOnly)
                // Does not grow with the text. A long press shows it large instead.
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 66, height: 50)
                .contentShape(.rect)
        }
        .buttonStyle(CapsuleButtonStyle())
        .disabled(!item.isEnabled)
        #if os(iOS)
        .accessibilityShowsLargeContentViewer { label }
        #else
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
