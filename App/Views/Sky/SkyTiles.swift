import CoreGraphics
import WeatherFrogKit

/// A tile of rain at one depth, for a `SkyDrift` that repeats on both axes.
struct RainTile: Sendable, Hashable {
    var size = CGSize(width: 260, height: 380)
    var count = 14
    var length: ClosedRange<Double> = 26...52
    var width = 1.2
    var light: ClosedRange<Double> = 0.3...0.55
    /// How far it goes to the right for each point down, the same as `speed.dx / speed.dy` of its drift.
    var slant = -0.24
    var color = LinearColor(hex: 0xffffff)
    var seed = 42

    var picture: SkyPicture {
        .tile("rain \(self)", size: size, reach: length.upperBound + width) { [self] context in
            var dice = Dice(seed)
            context.setLineCap(.round)
            context.setLineWidth(width)
            for _ in 0..<count {
                let start = CGPoint(x: dice.next() * size.width, y: dice.next() * size.height)
                let length = length.lowerBound + dice.next() * (length.upperBound - length.lowerBound)
                let light = light.lowerBound + dice.next() * (light.upperBound - light.lowerBound)
                let end = CGPoint(x: start.x + length * slant, y: start.y + length)
                // Bright at its foot, thin above. A stroke with a gradient is a clipped one.
                context.saveGState()
                context.move(to: start)
                context.addLine(to: end)
                context.replacePathWithStrokedPath()
                context.clip()
                if let shine = CGGradient(
                    colorsSpace: nil, colors: [color.ink(0), color.ink(light)] as CFArray, locations: nil) {
                    context.drawLinearGradient(shine, start: start, end: end, options: .drawsAfterEndLocation)
                }
                context.restoreGState()
            }
        }
    }
}

extension LinearColor {
    fileprivate func ink(_ opacity: Double) -> CGColor {
        CGColor(
            srgbRed: Self.screen(red), green: Self.screen(green), blue: Self.screen(blue), alpha: opacity)
    }
}
