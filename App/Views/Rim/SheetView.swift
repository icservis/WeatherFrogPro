import SwiftUI

/// The paper the forecast lies on, without its rows, lit at the upper edge.
struct SheetView: View {
    let stage: Stage
    let palette: Palette
    let isFrogAwake: Bool

    var body: some View {
        // Longer than the screen, so that its end stays out of sight when the page is pulled.
        let height = stage.size.height + 200
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        let motion = Motion(stage: stage)
        shape
            .fill(LinearGradient(
                stops: [
                    .init(color: Color(palette.lit), location: 0),
                    .init(color: Color(palette.paper), location: 300 / height),
                ],
                startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .topLeading) {
                EdgeFrogShadow(isAwake: isFrogAwake, size: stage.frogSize, palette: palette)
                    .follows(isNested: true) { motion.frogShadow($0) }
            }
            .overlay { RimLight(shape: shape, isDark: palette.isDark) }
            .overlay {
                // Half of the line is cut off with the shape.
                if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
            }
            .clipShape(shape)
            .frame(width: stage.size.width, height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// A hairline and a soft glow under it, both fading out down the sides.
private struct RimLight: View {
    let shape: UnevenRoundedRectangle
    let isDark: Bool

    var body: some View {
        ZStack {
            shape.stroke(.white.opacity(isDark ? 0.22 : 0.6), lineWidth: 5).blur(radius: 3)
            shape.stroke(.white.opacity(isDark ? 0.34 : 0.85), lineWidth: 2)
        }
        .mask(alignment: .top) {
            LinearGradient(colors: [.white, .white.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 44)
        }
    }
}
