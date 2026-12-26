import SwiftUI
import WeatherFrogKit

/// Rain or snow in front of the sky, drawn in one canvas. It fades near words, which it would make hard to read.
struct FallingView: View {
    let falling: Falling
    /// How strong wind drives the snow across: from -1, all to the left, to 1. Zero in weaker wind.
    var gust = 0.0
    /// Where words stand.
    var quiet: [CGRect] = []
    /// Something else lies over the page, or another page is on show.
    var isCovered = false
    /// The width over that of a phone. As many more fall, and none crosses the sky faster.
    var spread: CGFloat = 1

    var body: some View {
        if falling != .none {
            FallingClock(isCovered: isCovered) { time in
                Canvas { context, size in
                    for particle in Particle.all(falling, gust: gust, height: size.height * spread) {
                        if falling == .snow {
                            particle.drawSnow(in: context, size: size, time: time, gust: gust, spread: spread, quiet: quiet)
                        } else {
                            particle.drawRain(in: context, size: size, time: time, quiet: quiet)
                        }
                    }
                }
            }
        }
    }
}

/// Rain or snow that stands still in a small sky, such as that of a place in the list.
struct StandingFall: View {
    let falling: Falling
    /// Another picture for every number.
    let seed: Int
    /// Where words stand.
    var quiet: [CGRect] = []

    var body: some View {
        Canvas { context, size in
            for particle in Particle.few(falling, seed: seed) {
                if falling == .snow {
                    particle.drawSnow(in: context, size: size, time: 3.1, gust: 0, spread: 1, quiet: quiet)
                } else {
                    particle.drawRain(in: context, size: size, time: 3.1, quiet: quiet)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Drops that burst on the upper edge of the sheet, which lies `Splashes.edge` below the top of this view.
struct Splashes: View {
    var isCovered = false
    var count = 16

    nonisolated static let edge: CGFloat = 20

    private static let drops = Drop.scattered(64)

    var body: some View {
        FallingClock(isCovered: isCovered) { time in
            Canvas { context, size in
                for drop in Self.drops.prefix(count) { drop.draw(in: context, width: size.width, time: time) }
            }
        }
        .frame(height: Self.edge + Stage.corner)
    }

    private struct Drop {
        struct Spray { var side, height, size: Double }

        var x, start: Double
        var sprays: [Spray]

        static func scattered(_ count: Int) -> [Drop] {
            var dice = Dice(977)
            return (0..<count).map { _ in
                Drop(x: dice.next(), start: dice.next(), sprays: (0..<3).map { _ in
                    Spray(side: dice.next() * 2 - 1, height: 0.5 + dice.next() * 0.8, size: 0.5 + dice.next() * 0.8)
                })
            }
        }

        func draw(in context: GraphicsContext, width: CGFloat, time: Double) {
            let x = 25 + x * (width - 50)
            // From 0, where it hits, to 1, where it is gone.
            let age = (time * 1.5 + start).truncatingRemainder(dividingBy: 1)
            for spray in sprays {
                let center = CGPoint(
                    x: x + spray.side * 13 * age,
                    y: Splashes.edge + Stage.edge(at: x, width: width) - 1 - 44 * spray.height * age * (1 - age))
                let radius = spray.size * (1.3 - 0.6 * age)
                context.fill(
                    Path(ellipseIn: CGRect(
                        x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)),
                    with: .color(.white.opacity(0.75 * (1 - age))))
            }
        }
    }
}

/// The time of everything that falls. It stands still while nobody sees it.
private struct FallingClock<Content: View>: View {
    let isCovered: Bool
    @ViewBuilder let content: (_ time: Double) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || isCovered || scenePhase != .active)) { timeline in
            // With Reduce Motion always the same picture. The remainder keeps the fractions exact.
            content(reduceMotion
                ? 3.1 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One drop or flake. Every number is from 0 to 1.
private struct Particle {
    var isNear: Bool
    var x, start, length, speed, strength: Double

    /// So many fall on a sky of this height, and as many points a second.
    private static let usualHeight: CGFloat = 534
    // More than the largest iPad needs. Over a larger window on a Mac they fall a little thinner.
    private static let rain = make(1000, near: 4)
    private static let snow = make(750, near: 4)
    private static let blizzard = make(1150, near: 6)

    static func all(_ falling: Falling, gust: Double, height: CGFloat) -> ArraySlice<Particle> {
        let share = height / usualHeight
        return switch (falling, gust) {
        case (.none, _): []
        case (.rain, _): rain.prefix(Int(124 * share))
        case (.snow, 0): snow.prefix(Int(92 * share))
        case (.snow, _): blizzard.prefix(Int(142 * share))
        }
    }

    /// For a sky as low as a strip, which has more of them than its share.
    static func few(_ falling: Falling, seed: Int) -> [Particle] {
        switch falling {
        case .none: []
        case .rain: make(52, near: 4, seed: seed)
        case .snow: make(31, near: 4, seed: seed)
        }
    }

    /// Every one of so many is a near one.
    private static func make(_ count: Int, near: Int, seed: Int = 42) -> [Particle] {
        var dice = Dice(seed)
        return (0..<count).map { index in
            Particle(
                isNear: index.isMultiple(of: near), x: dice.next(), start: dice.next(), length: dice.next(),
                speed: dice.next(), strength: dice.next())
        }
    }

    /// From above the upper edge to below the lower one, over and over.
    private func y(_ size: CGSize, fallen: Double, beyond: CGFloat) -> Double {
        (start + fallen * Self.usualHeight / size.height).truncatingRemainder(dividingBy: 1)
            * (size.height + beyond) - beyond * 2 / 3
    }

    func drawSnow(in context: GraphicsContext, size: CGSize, time: Double, gust: Double, spread: CGFloat, quiet: [CGRect]) {
        let strength = 0.35 + strength * 0.4
        let radius = isNear ? 1.8 + length * 2.4 : 0.7 + length * 1.1
        let fallen = time * (isNear ? 0.1 + speed * 0.05 : 0.05 + speed * 0.03) * (1 + abs(gust) * 0.8)
        // Calm snow drifts a little to the left and sways.
        let drift = (x + fallen * (gust * 1.5 - 0.3) / spread).truncatingRemainder(dividingBy: 1)
        let sway = sin(time * 0.8 + length * 7) * 6 * (1 - abs(gust))
        let place = CGPoint(
            x: (drift < 0 ? drift + 1 : drift) * (size.width + 40) - 20 + sway, y: y(size, fallen: fallen, beyond: 20))
        let light = strength * loudness(at: place, beside: quiet)
        guard gust != 0 else {
            let flake = CGRect(x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius)
            context.fill(Path(ellipseIn: flake), with: .color(.white.opacity(light)))
            return
        }
        let streak = abs(gust) * (5 + radius * 6)
        let tail = CGPoint(x: place.x - (gust < 0 ? -streak : streak), y: place.y - streak * 0.42)
        context.stroke(
            Path { $0.addLines([place, tail]) },
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(light), location: 0),
                    .init(color: .white.opacity(light / 2), location: 0.18),
                    .init(color: .white.opacity(0), location: 1),
                ]),
                startPoint: place, endPoint: tail),
            style: StrokeStyle(lineWidth: radius * 1.5, lineCap: .round))
    }

    func drawRain(in context: GraphicsContext, size: CGSize, time: Double, quiet: [CGRect]) {
        let slant = 0.24
        let y = y(size, fallen: time * (isNear ? 1.5 + speed * 0.5 : 0.9 + speed * 0.3), beyond: 60)
        let length = isNear ? 26 + length * 26 : 12 + length * 16
        // Wider than the page, because the drops drift to the left on their way.
        let from = CGPoint(x: x * (size.width + 158) - 20 - y * slant, y: y)
        let to = CGPoint(x: from.x - length * slant, y: y + length)
        let middle = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
        let loudness = [from, middle, to].reduce(1) { min($0, self.loudness(at: $1, beside: quiet)) }
        let light = (isNear ? 0.3 + strength * 0.25 : 0.2 + strength * 0.16) * loudness
        context.stroke(
            Path { $0.addLines([from, to]) },
            with: .linearGradient(
                Gradient(colors: [.white.opacity(0), .white.opacity(light)]), startPoint: from, endPoint: to),
            style: StrokeStyle(lineWidth: isNear ? 1.2 : 0.9, lineCap: .round))
    }

    /// From 0 up to 3 pt beside words to 1 from 21 pt on.
    private func loudness(at place: CGPoint, beside quiet: [CGRect]) -> Double {
        quiet.reduce(1) { loudness, words in
            let distance = hypot(
                max(words.minX - place.x, 0, place.x - words.maxX), max(words.minY - place.y, 0, place.y - words.maxY))
            return min(loudness, max(0, (distance - 3) / 18))
        }
    }
}
