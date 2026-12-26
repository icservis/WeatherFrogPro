import SwiftUI
import WeatherFrogKit

/// Snow on the upper edge of the sheet, which lies `LyingSnow.edge` below the top of this view.
struct LyingSnow: View {
    nonisolated static let edge: CGFloat = 20

    /// On a wide sheet there are more heaps, not wider ones.
    var isWide = false

    private typealias Heap = (x: CGFloat, width: CGFloat, height: CGFloat)

    /// The heaps: where, how far to either side, how high.
    private static let heaps: [Heap] = [
        (52, 30, 7), (84, 18, 5), (120, 26, 5), (170, 60, 4), (250, 60, 4), (312, 24, 5), (346, 22, 6.5), (372, 14, 4),
    ]
    /// The width of the drawing they were set on.
    private static let drawnWidth: CGFloat = 402

    private static func scattered(over width: CGFloat) -> [Heap] {
        var dice = Dice(31)
        var heaps: [Heap] = []
        var x: CGFloat = 48
        while x < width - 20 {
            heaps.append((x, 18 + dice.next() * 44, 3 + dice.next() * 5))
            x += 34 + dice.next() * 60
        }
        return heaps
    }

    var body: some View {
        Canvas { context, size in
            context.addFilter(.shadow(color: Color(red: 0.31, green: 0.14, blue: 0).opacity(0.35), radius: 1.5, y: 1.5))
            context.translateBy(x: 0, y: Self.edge)
            let shape = isWide
                ? Self.shape(Self.scattered(over: size.width), drawnWidth: size.width, width: size.width)
                : Self.shape(Self.heaps, drawnWidth: Self.drawnWidth, width: size.width)
            context.fill(shape, with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white, location: 0),
                    .init(color: Color(LinearColor(hex: 0xeef2fc)), location: 0.6),
                    .init(color: Color(LinearColor(hex: 0xc3cfec)), location: 1),
                ]),
                startPoint: CGPoint(x: 0, y: -9), endPoint: CGPoint(x: 0, y: 6)))
        }
        .frame(height: Self.edge + Stage.corner)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func shape(_ heaps: [Heap], drawnWidth: CGFloat, width: CGFloat) -> Path {
        let places = Array(stride(from: 16, through: width - 10, by: 1.5))
        /// The snow thins out where the edge goes down.
        func share(_ x: CGFloat) -> CGFloat { min(1, max(0, (x - 16) / 26)) * min(1, max(0, (width - 10 - x) / 22)) }
        let top = places.map { x in
            let height = heaps.reduce(0) { sum, heap in
                let distance = (x * drawnWidth / width - heap.x) / heap.width
                return sum + heap.height * exp(-distance * distance)
            }
            return CGPoint(x: x, y: Stage.edge(at: x, width: width) - height * share(x))
        }
        // Where it hangs over.
        let foot = places.reversed().map { x in
            let depth = 2.6 + 1.5 * sin(x / 9.3) + 1.1 * sin(x / 4.1 + 2)
            return CGPoint(x: x, y: Stage.edge(at: x, width: width) + depth * share(x))
        }
        return Path { path in
            path.addLines(top + foot)
            path.closeSubpath()
        }
    }
}
