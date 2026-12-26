import SwiftUI

/// The paper the forecast lies on, without its rows, lit at the upper edge.
struct SheetView: View {
    let stage: Stage
    let palette: Palette
    let isFrogAwake: Bool

    var body: some View {
        let motion = Motion(stage: stage)
        // Longer than the screen, so that its end stays out of sight when the page is pulled.
        SheetPaper(size: CGSize(width: stage.size.width, height: stage.size.height + 200), palette: palette) {
            EdgeFrogShadow(isAwake: isFrogAwake, size: stage.frogSize, palette: palette)
                .follows(isNested: true) { motion.frogShadow($0) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A sheet's shape, light and edge, with what throws a shadow on it.
struct SheetPaper<Shadow: View>: View {
    let size: CGSize
    let palette: Palette
    @ViewBuilder let shadow: Shadow

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        shape
            .fill(LinearGradient(
                stops: [
                    .init(color: Color(palette.lit), location: 0),
                    .init(color: Color(palette.paper), location: 300 / max(300, size.height)),
                ],
                startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .topLeading) { shadow }
            .overlay { SheetEdge(palette: palette) }
            .clipShape(shape)
            .frame(width: size.width, height: size.height)
    }
}

/// The light along a sheet's upper edge, or its line for more contrast. Cut it off with the sheet's shape.
struct SheetEdge: View {
    let palette: Palette

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        RimLight(shape: shape, isDark: palette.isDark)
            .overlay {
                // Half of the line is cut off with the shape.
                if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
            }
            .allowsHitTesting(false)
    }
}

/// A hairline and a soft glow under it, both fading out down the sides.
struct RimLight: View {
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
