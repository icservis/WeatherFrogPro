import SwiftUI
import WeatherFrogKit

/// The sheet of the hour that is read, over those of the hours, and the frog who holds its edge.
struct ReadoutSheet: View {
    let sheet: HourSheet

    var body: some View {
        let (stage, palette) = (sheet.stage, sheet.palette)
        let edge = stage.shelf ?? 0
        let frog = sheet.inWindow(stage.frog)
        let unit = frog.width / 320
        let size = CGSize(width: stage.window.width, height: stage.window.height - edge + Stage.corner)
        ZStack(alignment: .topLeading) {
            SheetCast(palette: palette)
                .frame(width: size.width, height: SheetCast.height + Stage.corner)
                .offset(y: edge - SheetCast.height)
            SheetPaper(size: size, palette: palette) {
                EdgeFrogShadow(isAwake: true, size: frog.size, palette: palette)
                    .offset(x: frog.minX + 9 * unit, y: frog.minY - edge + 10 * unit)
            }
            .offset(y: edge)
            LivingFrog(mood: FrogMood(sheet.layout.sky.backdrop), size: frog.size)
                .offset(x: frog.minX, y: frog.minY)
        }
        .frame(width: stage.window.width, height: stage.window.height, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The shadow the sheet casts on what lies under it. Drawn once: the hours move behind it.
private struct SheetCast: View {
    let palette: Palette

    static let height: CGFloat = 36

    var body: some View {
        Canvas { context, size in
            let shape = UnevenRoundedRectangle(
                topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
            context.addFilter(.blur(radius: 10))
            context.fill(
                shape.path(in: CGRect(x: -20, y: Self.height - 5, width: size.width + 40, height: 200)),
                with: .color(Color(palette.cast).opacity(palette.isDark ? 0.7 : 0.15)))
        }
    }
}
