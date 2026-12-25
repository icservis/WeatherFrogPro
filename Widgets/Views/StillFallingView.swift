import SwiftUI
import WeatherFrogKit

/// Rain, snow or stars that stand still, because nothing in a widget may move. Smaller and fewer than those of
/// the app, and none in front of a word.
struct StillFallingView: View {
    let scenery: Scenery
    /// They thin out to nothing below it.
    let horizon: CGFloat
    let words: [CGRect]

    var body: some View {
        Canvas { context, size in
            // Scattered, but the same every time.
            var chance = Chance(state: scenery.falling == .rain ? 42 : 11)
            let area = size.width * horizon / 19_000
            switch scenery.falling {
            case .rain:
                for _ in 0..<Int((26 * area).rounded(.up)) { drop(&chance, in: context, size: size) }
            case .snow:
                for _ in 0..<Int((26 * area).rounded(.up)) { flake(&chance, in: context, size: size) }
            case .none where scenery.backdrop == .night:
                for _ in 0..<Int((20 * area).rounded(.up)) { star(&chance, in: context, size: size) }
            case .none: break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func isFree(_ point: CGPoint) -> Bool {
        !words.contains { $0.insetBy(dx: -3, dy: -3).contains(point) }
    }

    private func drop(_ chance: inout Chance, in context: GraphicsContext, size: CGSize) {
        let from = CGPoint(x: chance.next() * (size.width + 20), y: chance.next() * horizon)
        let length = 7 + chance.next() * 10
        let light = 0.2 + chance.next() * 0.22
        let to = CGPoint(x: from.x - length * 0.24, y: from.y + length)
        let middle = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
        guard isFree(from), isFree(middle), isFree(to) else { return }
        var line = Path()
        line.move(to: from)
        line.addLine(to: to)
        let color = Color(.sRGB, red: 235 / 255, green: 248 / 255, blue: 248 / 255, opacity: light)
        context.stroke(
            line,
            with: .linearGradient(Gradient(colors: [color.opacity(0), color]), startPoint: from, endPoint: to),
            style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
    }

    private func flake(_ chance: inout Chance, in context: GraphicsContext, size: CGSize) {
        let light = 0.25 + chance.next() * 0.35
        let middle = CGPoint(x: chance.next() * size.width, y: chance.next() * horizon)
        dot(at: middle, radius: 0.5 + pow(chance.next(), 3) * 1.6, light: light, in: context)
    }

    private func star(_ chance: inout Chance, in context: GraphicsContext, size: CGSize) {
        let light = 0.3 + chance.next() * 0.55
        let middle = CGPoint(x: chance.next() * size.width, y: pow(chance.next(), 1.3) * horizon * 0.75)
        dot(at: middle, radius: 0.35 + chance.next() * 0.35, light: light, in: context)
    }

    private func dot(at middle: CGPoint, radius: CGFloat, light: Double, in context: GraphicsContext) {
        guard isFree(middle) else { return }
        let frame = CGRect(x: middle.x - radius, y: middle.y - radius, width: 2 * radius, height: 2 * radius)
        context.fill(Path(ellipseIn: frame), with: .color(.white.opacity(light)))
    }

    private struct Chance {
        var state: Int

        mutating func next() -> Double {
            state = state * 16807 % 2_147_483_647
            return Double(state) / 2_147_483_647
        }
    }
}
