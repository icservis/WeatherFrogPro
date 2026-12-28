import SwiftUI
import WeatherFrogKit

/// The three buttons at the foot in glass, under which the page goes on: Places and Chart in one capsule, the search
/// as a drop of its own.
struct FootBar: View {
    let places: FloatingCapsule.Item
    let chart: FloatingCapsule.Item
    let find: FloatingCapsule.Item
    let palette: Palette

    var body: some View {
        if #available(iOS 26, macOS 26, *) {
            // On each piece the container would swallow the shadow.
            GlassEffectContainer(spacing: 0) { pieces }.modifier(FootShadow())
        } else {
            pieces
        }
    }

    private var pieces: some View {
        FootRow {
            HStack(spacing: 0) {
                FootButton(item: places, hasWord: true)
                FootButton(item: chart, hasWord: true)
            }
            .padding(.horizontal, FootStand.ends)
            .modifier(ground)
            FootButton(item: find).modifier(ground)
        }
        .foregroundStyle(Color(palette.ink))
    }

    private var ground: FootGround<Capsule> { FootGround(palette: palette, shape: .capsule) }
}

/// Puts the two pieces where `FootStand` says.
private struct FootRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: FootStand.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let stand = FootStand(width: bounds.width)
        for (piece, frame) in zip(subviews, [stand.pair, stand.find]) {
            piece.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size))
        }
    }
}

struct FootButton: View {
    let item: FloatingCapsule.Item
    var hasWord = false

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: item.action) {
            face
                .frame(width: hasWord ? FootStand.button : FootStand.height, height: FootStand.height)
                .contentShape(.capsule)
        }
        // Its small word can still be read.
        .buttonStyle(CapsuleButtonStyle(asleep: 0.62))
        #if os(iOS)
        .largeSign(label, action: item.action)
        #endif
        .disabled(!item.isEnabled)
        #if os(macOS)
        .help(item.title)
        #endif
    }

    /// A word that would have to be larger than its button goes. A long press shows it large instead.
    @ViewBuilder private var face: some View {
        if hasWord, !typeSize.isAccessibilitySize {
            VStack(spacing: 3) {
                Image(systemName: item.symbol).font(.system(size: 19, weight: .medium)).frame(height: 24)
                item.title.font(.caption2.weight(.semibold)).lineLimit(1)
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.title)
        } else {
            label.labelStyle(.iconOnly).font(.system(size: 21, weight: .medium))
        }
    }

    private var label: some View {
        Label { item.title } icon: { Image(systemName: item.symbol) }
    }
}

/// Glass from iOS 26 and macOS 26 on, a material with a lit edge before, plain paper for those who
/// want nothing to shine through.
struct FootGround<Ground: InsettableShape>: ViewModifier {
    let palette: Palette
    let shape: Ground

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color(palette.paper), in: shape)
                .overlay { edge(palette.outline ?? palette.ink2) }
                .shadow(color: .black.opacity(0.14), radius: 14, y: 9)
        } else if #available(iOS 26, macOS 26, *) {
            // What is bright on dark paper would leave light signs without contrast.
            content
                // Outside of the glass the container would swallow it.
                .overlay { palette.outline.map(edge) }
                .glassEffect(
                    .regular.tint(palette.isDark ? Color(palette.paper).opacity(0.4) : nil).interactive(),
                    in: shape)
        } else {
            content
                // By itself the material is grey on every paper.
                .background(Color(palette.paper).opacity(palette.isDark ? 0.4 : 0.92), in: shape)
                .background(.regularMaterial, in: shape)
                .overlay { litEdge }
                .overlay { shape.stroke(.black.opacity(0.08), lineWidth: 0.5).allowsHitTesting(false) }
                .overlay { palette.outline.map(edge) }
                .shadow(color: .black.opacity(0.14), radius: 15, y: 10)
                .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
        }
    }

    private func edge(_ color: LinearColor) -> some View {
        shape.strokeBorder(Color(color), lineWidth: 1.5).allowsHitTesting(false)
    }

    private var litEdge: some View {
        let light = [Color.white.opacity(palette.isDark ? 0.3 : 0.95), .white.opacity(palette.isDark ? 0.06 : 0.4)]
        return shape
            .strokeBorder(LinearGradient(colors: light, startPoint: .top, endPoint: .bottom), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

/// Of the glass, where nothing lies under it: light glass on light paper would hardly be seen. The other grounds have
/// one of their own.
struct FootShadow: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.shadow(color: .black.opacity(reduceTransparency ? 0 : 0.14), radius: 14, y: 8)
        } else {
            content
        }
    }
}
