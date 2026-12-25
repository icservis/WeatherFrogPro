import SwiftUI
import WeatherFrogKit

/// Rain or snow in front of the sky, drawn in one canvas.
struct FallingView: View {
    let falling: Falling
    /// Something else lies over the page, or another page is on show.
    var isCovered = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        if falling != .none {
            TimelineView(.animation(paused: reduceMotion || isCovered || scenePhase != .active)) { timeline in
                // With Reduce Motion always the same picture. The remainder keeps the fractions exact.
                let time = reduceMotion
                    ? 3.1 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
                Canvas { context, size in
                    if falling == .snow {
                        for flake in Particle.snow { flake.drawSnow(in: context, size: size, time: time) }
                    } else {
                        for drop in Particle.rain { drop.drawRain(in: context, size: size, time: time) }
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// One drop or flake. Every number is from 0 to 1.
private struct Particle {
    var isNear: Bool
    var x, start, length, speed, strength: Double

    static let rain = make(124)
    static let snow = make(92)

    /// Scattered, but the same at every start.
    private static func make(_ count: Int) -> [Particle] {
        var state = 42
        func next() -> Double {
            state = state * 16807 % 2_147_483_647
            return Double(state) / 2_147_483_647
        }
        return (0..<count).map { index in
            Particle(
                isNear: index.isMultiple(of: 4), x: next(), start: next(), length: next(), speed: next(),
                strength: next())
        }
    }

    /// From above the upper edge to below the lower one, over and over.
    private func y(_ size: CGSize, fallen: Double) -> Double {
        (start + fallen).truncatingRemainder(dividingBy: 1) * (size.height + 60) - 40
    }

    func drawSnow(in context: GraphicsContext, size: CGSize, time: Double) {
        let y = y(size, fallen: time * (0.05 + speed * 0.06))
        let radius = isNear ? 1.8 + length * 2.4 : 0.7 + length * 1.1
        let flake = CGRect(x: x * size.width - radius, y: y - radius, width: 2 * radius, height: 2 * radius)
        context.fill(Path(ellipseIn: flake), with: .color(.white.opacity(0.35 + strength * 0.4)))
    }

    func drawRain(in context: GraphicsContext, size: CGSize, time: Double) {
        let slant = 0.24
        let y = y(size, fallen: time * (isNear ? 1.5 + speed * 0.5 : 0.9 + speed * 0.3))
        let length = isNear ? 26 + length * 26 : 12 + length * 16
        // Wider than the page, because the drops drift to the left on their way.
        let from = CGPoint(x: x * (size.width + 158) - 20 - y * slant, y: y)
        let to = CGPoint(x: from.x - length * slant, y: y + length)
        var line = Path()
        line.move(to: from)
        line.addLine(to: to)
        let light = Color.white.opacity(isNear ? 0.3 + strength * 0.25 : 0.2 + strength * 0.16)
        context.stroke(
            line,
            with: .linearGradient(Gradient(colors: [.white.opacity(0), light]), startPoint: from, endPoint: to),
            style: StrokeStyle(lineWidth: isNear ? 1.2 : 0.9, lineCap: .round))
    }
}
