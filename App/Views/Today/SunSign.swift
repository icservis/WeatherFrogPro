import SwiftUI
import WeatherFrogKit

/// The sun of this app: a ball of fire, white hot in the middle and gold at its edge, in its own shine.
struct SunSign: View {
    let isDark: Bool

    var body: some View {
        SunBall(fire: SunBall.gold)
            .frame(width: 28, height: 28)
            .background {
                if isDark {
                    SunShine(color: 0xffab2e, strength: 0.95, start: 0.36).frame(width: 72, height: 72)
                } else {
                    // White under the gold: half clear gold on a blue sky turns green.
                    SunShine(color: 0xfff9ec, strength: 0.8, start: 0.36).frame(width: 76, height: 76)
                    SunShine(color: 0xffbc34, strength: 0.95, start: 0.38).frame(width: 66, height: 66)
                }
            }
            .frame(width: 2 * SunStand.sun, height: 2 * SunStand.sun)
    }
}

/// Light that falls off without a step or an end, from `start` (a share of the radius) outward.
private struct SunShine: View {
    let color: UInt32, strength: Double, start: Double

    var body: some View {
        let stops = (0...12).map { step in
            let way = Double(step) / 12
            return Gradient.Stop(
                color: Color(LinearColor(hex: color)).opacity(strength * pow(1 - way, 3)),
                location: start + (1 - start) * way)
        }
        Circle().fill(EllipticalGradient(stops: stops))
    }
}

/// Lit from the middle outward: a sun has no side in the shade.
private struct SunBall: View {
    static let gold: [UInt32] = [0xfffbdc, 0xffea80, 0xffd03a, 0xffba2e]

    /// Four colours from the middle to the edge.
    let fire: [UInt32]

    var body: some View {
        let colors = fire.map { Color(LinearColor(hex: $0)) }
        Circle().fill(EllipticalGradient(stops: [
            .init(color: colors[0], location: 0), .init(color: colors[1], location: 0.5),
            .init(color: colors[2], location: 0.8), .init(color: colors[3], location: 0.91),
            // The last bit fades, so that the edge melts into the shine.
            .init(color: colors[3].opacity(0), location: 1),
        ]))
    }
}

/// Half a sun on the ground, where the line crosses it: gold when it rises, deep red when it sets.
struct HalfSunSign: View {
    let isSunrise: Bool

    static let size = CGSize(width: 26, height: 13)

    var body: some View {
        SunBall(fire: isSunrise ? SunBall.gold : [0xffc766, 0xff8a3e, 0xf2502e, 0xe33e30])
            .frame(width: 18, height: 18)
            .background {
                SunShine(color: isSunrise ? 0xffbc34 : 0xe84a38, strength: 0.95, start: 0.6)
                    .frame(width: 26, height: 26)
            }
            .offset(y: 9)
            .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
            .clipped()
    }
}

/// The full moon with its seas and craters, lit from the upper left.
struct MoonSign: View {
    let isDark: Bool

    var body: some View {
        let size = 2 * SunStand.moon
        let body: [(UInt32, CGFloat)] = isDark
            ? [(0xffffff, 0), (0xe6eaff, 0.45), (0xb4bde8, 0.8), (0x7f8ac4, 1)]
            : [(0xf7f8ff, 0), (0xd3d9f6, 0.45), (0x9ba6da, 0.8), (0x6572b4, 1)]
        let sea = Color(LinearColor(hex: isDark ? 0x8e99cf : 0x7581bf))
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [sea.opacity(isDark ? 0.5 : 0.34), sea.opacity(0)], center: .center,
                    startRadius: SunStand.moon - 2, endRadius: SunStand.moon + 9))
                .frame(width: size + 18, height: size + 18)
            Canvas { context, _ in
                context.translateBy(x: 4, y: 4)
                context.fillLit(CGPoint(x: SunStand.moon, y: SunStand.moon), radius: SunStand.moon, body, reach: 21)
                for (x, y, radius) in Self.craters {
                    let round = Path(ellipseIn: CGRect(
                        x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
                    // The lower edge of a hollow catches the light.
                    context.fill(round.offsetBy(dx: 0.3, dy: 0.6), with: .color(.white.opacity(0.55)))
                    context.fill(round, with: .color(sea.opacity(0.55)))
                }
            }
            .frame(width: size + 8, height: size + 8)
        }
        .frame(width: size, height: size)
    }

    private static let craters: [(CGFloat, CGFloat, CGFloat)] = [
        (9.4, 9, 3.4), (16.6, 7.2, 1.9), (17.4, 14.6, 2.9), (9.2, 17.6, 2.1), (14.2, 20.6, 1.4), (4.9, 14, 1.2),
    ]
}

extension GraphicsContext {
    /// A ball lit from the upper left, with a fine light on its upper edge. A shape would be cut at its own edges
    /// where they fall between two pixels.
    fileprivate func fillLit(_ middle: CGPoint, radius: CGFloat, _ colors: [(UInt32, CGFloat)], reach: CGFloat) {
        let frame = CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius)
        let round = Path(ellipseIn: frame)
        fill(round, with: .radialGradient(
            Gradient(stops: colors.map { .init(color: Color(LinearColor(hex: $0.0)), location: $0.1) }),
            center: CGPoint(x: middle.x - radius * 0.24, y: middle.y - radius * 0.44), startRadius: 0, endRadius: reach))
        let crest = Path(ellipseIn: frame.insetBy(dx: 0.2, dy: 0.2).offsetBy(dx: 0, dy: 0.6))
        within(round).stroke(crest, with: .linearGradient(
            Gradient(colors: [.white.opacity(0.85), .white.opacity(0)]), startPoint: frame.origin,
            endPoint: CGPoint(x: frame.minX, y: middle.y)), lineWidth: 1.1)
    }
}
