import SwiftUI
import WeatherFrogKit

/// The day as a landscape: a hill of the sky's own colours over the ground, and the night in the hollows under it.
/// What is over of the day is quieter than what is to come.
struct SunDrawing: View {
    let arc: SunArc
    let stand: SunStand
    let palette: Palette

    /// So much of its strength is gone from what is over.
    private static let past = 0.3

    var body: some View {
        Canvas { context, size in
            context.drawLayer { picture in
                scene(in: picture, width: size.width)
                // Quieter up to now, with a soft end around the sun.
                let now = stand.center.x
                // The moon stands at the edge of the night, not in it, and hides nothing of the change.
                let soft: CGFloat = stand.isUp ? 44 : 110
                let end = now + soft
                picture.blendMode = .destinationOut
                picture.fill(
                    Path(CGRect(x: 0, y: 0, width: end, height: size.height)),
                    with: .linearGradient(
                        Gradient(stops: (0...8).map { step in
                            let way = Double(step) / 8
                            return .init(
                                color: .black.opacity(Self.past * (1 - way * way * (3 - 2 * way))),
                                location: max(0, (now + (2 * way - 1) * soft) / end))
                        }),
                        startPoint: .zero, endPoint: CGPoint(x: end, y: 0)))
            }
        }
        .padding(.bottom, -3)
        .drawnFromLeft()
        .accessibilityHidden(true)
    }

    private func scene(in context: GraphicsContext, width: CGFloat) {
        let isDark = palette.isDark
        let ground = arc.ground(width: width)

        // It fades with its depth, or the long nights of winter would outweigh the day.
        let nights: [(color: UInt32, depth: CGFloat, strength: Double)] = isDark
            ? [(0x5a4a86, 0, 1), (0x2b3579, 26, 0.95), (0x26317a, 60, 0.65), (0x232f7c, 110, 0.28),
               (0x232f7c, 170, 0.06)]
            : [(0x7d6aa8, 0, 1), (0x35438f, 26, 0.95), (0x35438f, 60, 0.65), (0x3a4a9c, 110, 0.28),
               (0x3a4a9c, 170, 0.06)]
        let night = context.under(arc.horizon, width: width).within(ground)
        night.fill(ground, with: .linearGradient(
            Gradient(stops: nights.map {
                .init(color: Color(LinearColor(hex: $0.color)).opacity($0.strength), location: $0.depth / 170)
            }),
            startPoint: CGPoint(x: 0, y: arc.horizon), endPoint: CGPoint(x: 0, y: arc.horizon + 170)))
        stars(in: night, width: width)

        let day = context.over(arc.horizon, width: width)
        day.fill(ground, with: .linearGradient(
            SunLight.sky(isDark: isDark, kind: arc.kind).gradient(down: arc), startPoint: CGPoint(x: 0, y: arc.peak),
            endPoint: CGPoint(x: 0, y: min(arc.foot, arc.horizon))))
        line(in: context, width: width)
    }

    private func line(in context: GraphicsContext, width: CGFloat) {
        let line = arc.line(width: width)
        context.under(arc.horizon, width: width)
            .stroke(line, with: .color(Color(LinearColor(hex: palette.isDark ? 0x8d9be6 : 0x4a59ad))), lineWidth: 3)
        let day = context.over(arc.horizon, width: width)
        // Yellow on white paper is too weak for eyes that ask for more contrast.
        if !palette.isDark, let edge = palette.outline { day.stroke(line, with: .color(Color(edge)), lineWidth: 6.5) }
        day.stroke(line, with: .linearGradient(
            SunLight.line(isDark: palette.isDark).gradient(arc), startPoint: .zero,
            endPoint: CGPoint(x: width, y: 0)), lineWidth: 4.5)
        // Light on its crest.
        day.stroke(
            line.offsetBy(dx: 0, dy: -0.4), with: .color(.white.opacity(palette.isDark ? 0.5 : 0.4)), lineWidth: 1.2)
    }

    private func stars(in context: GraphicsContext, width: CGFloat) {
        var dice = Dice(4711)
        var places: [CGPoint] = []
        for _ in 0..<70 {
            let place = CGPoint(x: dice.next() * width, y: arc.horizon + 7 + dice.next() * 130)
            let radius = 0.45 + dice.next() * 0.65
            let light = 0.45 + dice.next() * 0.5
            // None on the line, which would look frayed, and none on another.
            guard place.y < arc.height(at: place.x / width) - 5,
                  places.allSatisfy({ hypot(place.x - $0.x, place.y - $0.y) > 8 })
            else { continue }
            places.append(place)
            context.fill(
                Path(ellipseIn: CGRect(
                    x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius)),
                with: .color(.white.opacity(light)))
        }
    }
}

/// The ground: a fine line of light, red where the sun comes and goes. It lies over the foot of the suns.
struct SunHorizon: View {
    let arc: SunArc
    let isDark: Bool

    var body: some View {
        Canvas { context, size in
            let glow = Color(LinearColor(hex: isDark ? 0xffa463 : 0xff8c52))
            let calm = Color(LinearColor(hex: isDark ? 0x7f8cc8 : 0x8f97b8))
            let (width, y) = (size.width, arc.horizon)
            context.fill(Path(CGRect(x: 0, y: y - 0.5, width: width, height: 1)), with: .color(calm.opacity(0.5)))
            guard arc.kind == .rises, let up = arc.span(over: y) else { return }
            for place in [up.lowerBound * width, up.upperBound * width] {
                for (reach, height, strength) in [(CGFloat(70), CGFloat(1.5), 1.0), (44, 9, 0.28)] {
                    var flat = context
                    flat.translateBy(x: place, y: y)
                    flat.scaleBy(x: 1, y: height / (2 * reach))
                    flat.fill(
                        Path(ellipseIn: CGRect(x: -reach, y: -reach, width: 2 * reach, height: 2 * reach)),
                        with: .radialGradient(
                            Gradient(colors: [glow.opacity(strength), glow.opacity(0)]), center: .zero,
                            startRadius: 0, endRadius: reach))
                }
            }
        }
        .drawnFromLeft()
    }
}

extension SunArc {
    /// Between the line and the ground, over and under it.
    func ground(width: CGFloat) -> Path {
        var area = line(width: width)
        area.addLine(to: CGPoint(x: width, y: horizon))
        area.addLine(to: CGPoint(x: 0, y: horizon))
        area.closeSubpath()
        return area
    }
}

extension GraphicsContext {
    /// Draws nothing outside.
    func within(_ path: Path) -> GraphicsContext {
        var part = self
        part.clip(to: path)
        return part
    }

    func over(_ y: CGFloat, width: CGFloat) -> GraphicsContext {
        within(Path(CGRect(x: -20, y: -40, width: width + 40, height: y + 40)))
    }

    func under(_ y: CGFloat, width: CGFloat) -> GraphicsContext {
        within(Path(CGRect(x: -20, y: y, width: width + 40, height: 400)))
    }
}
