import SwiftUI
import WeatherFrogKit

/// Clear glass, through which the sky still shows. The glass over paper would be
/// a white disc here, or in the dark not enough ground for a light cross on a hot sky.
struct SkyGlass<Ground: InsettableShape>: ViewModifier {
    let palette: Palette
    let shape: Ground

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.roundButtonGround) private var ground

    func body(content: Content) -> some View {
        Group {
            if reduceTransparency || palette.outline != nil {
                content.background(Color(palette.paper), in: shape)
            } else if let ground {
                content
                    .background(ground, in: shape)
                    .overlay {
                        shape
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.7), .white.opacity(0.25)], startPoint: .top,
                                    endPoint: .bottom),
                                lineWidth: 1)
                            .allowsHitTesting(false)
                    }
            } else if #available(iOS 26, macOS 26, *) {
                content.glassEffect(.clear.tint(tint).interactive(), in: shape)
            } else {
                content
                    .background(tint, in: shape)
                    .background(.ultraThinMaterial, in: shape)
                    .overlay { shape.strokeBorder(.white.opacity(palette.isDark ? 0.2 : 0.6), lineWidth: 1) }
            }
        }
        .overlay {
            if let outline = palette.outline {
                shape.strokeBorder(Color(outline), lineWidth: 1.5).allowsHitTesting(false)
            }
        }
        .shadow(color: .black.opacity(0.14), radius: 14, y: 9)
    }

    private var tint: Color {
        palette.isDark ? Color(LinearColor(hex: 0x465260)).opacity(0.5) : .white.opacity(0.36)
    }
}
