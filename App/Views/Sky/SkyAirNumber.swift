import SwiftUI
import WeatherFrogKit

/// The weather on the giant number itself: snow on its shoulders, or drops that run down it.
struct AirNumberWeather: View {
    let scene: SkyScene

    var body: some View {
        AirNumberSkin(weather: scene.weather, number: scene.number, isCovered: scene.isCovered)
            .follows { [motion = scene.motion, height = scene.number.height] in motion.figure(height, $0) }
    }
}

/// The same on a number that stands.
struct AirNumberSkin: View {
    let weather: SkyWeather
    let number: TemperatureFigure
    var isCovered = false
    /// The snow is painted for a number as high as a multiple of this and shown smaller. So a number that grows with
    /// its window needs no new picture for every point.
    var step: CGFloat?

    private static let air: CGFloat = 16

    var body: some View {
        let height = number.height
        let size = CGSize(width: number.width + 2 * Self.air, height: height + 2 * Self.air)
        ZStack(alignment: .topLeading) {
            switch weather.fall {
            case .snow:
                SkyLayers(drifts: [snow], isCovered: isCovered)
            case .rain where weather.strength > 0.25:
                SkyLayers(drifts: drops, isCovered: isCovered)
                    .mask {
                        number.outline.union(number.ring).path(in: .zero)
                            .offset(x: Self.air, y: Self.air)
                            .fill(.black)
                    }
            default:
                EmptyView()
            }
        }
        .recolors()
        // The digits stand from left to right in every language. The system would mirror the shape, not the drops.
        .environment(\.layoutDirection, .leftToRight)
        .frame(width: size.width, height: size.height)
        .padding(-Self.air)
        .frame(width: number.width, height: height, alignment: .topLeading)
    }

    private var snow: SkyDrift {
        let air = Self.air, scale = step.map { ($0 * (number.height / $0).rounded(.up)) / number.height } ?? 1
        let number = scale == 1 ? number : number.scaled(scale)
        let size = CGSize(width: number.width + 2 * air, height: number.height + 2 * air)
        let outline = number.outline.union(number.ring)
        let bounds = number.outline.boundingRect
        return SkyDrift(
            id: "snow", picture: .snowcap(outline, "\(bounds) \(number.width)", size: size, air: air,
                depth: (4 + 7 * weather.strength) * (step == nil ? 1 : number.height / Stage.figureHeight)),
            frame: CGRect(
                x: air - air / scale, y: air - air / scale, width: size.width / scale, height: size.height / scale),
            repeats: [])
    }

    /// A few large ones that cling, and fewer that run. Their tiles are wider than any number, so none is seen twice.
    private var drops: [SkyDrift] {
        let strength = weather.strength
        let still = CGSize(width: 420, height: 330), slow = CGSize(width: 390, height: 360),
            quick = CGSize(width: 440, height: 520)
        return [
            SkyDrift(
                id: "drops", picture: .drops(still, count: Int(52 + 40 * strength), radius: 1.5...4.6, seed: 5),
                frame: CGRect(origin: .zero, size: still), repeats: .both),
            SkyDrift(
                id: "slow drops",
                picture: .drops(slow, count: Int(5 + 5 * strength), radius: 3.2...4.4, seed: 9, trail: 46),
                frame: CGRect(origin: .zero, size: slow), repeats: .both, speed: CGVector(dx: 0, dy: 9)),
            SkyDrift(
                id: "quick drops",
                picture: .drops(quick, count: Int(3 + 6 * strength), radius: 3.6...5, seed: 23, trail: 110),
                frame: CGRect(origin: .zero, size: quick), repeats: .both, speed: CGVector(dx: 0, dy: 44)),
        ]
    }
}

extension SkyPicture {
    /// Snow on everything of a shape that looks upwards, thinner the steeper it is.
    static func snowcap(_ shape: Path, _ name: String, size: CGSize, air: CGFloat, depth: Double) -> SkyPicture {
        SkyPicture(name: "snowcap \(name) \(depth)") {
            let scale: CGFloat = 2
            let pixels = CGSize(width: size.width * scale, height: size.height * scale)
            guard let ground = SkyStock.canvas(pixels), let context = SkyStock.canvas(pixels), let data = ground.data
            else { return nil }
            for one in [ground, context] {
                one.translateBy(x: 0, y: CGFloat(one.height))
                one.scaleBy(x: scale, y: -scale)
                one.translateBy(x: air, y: air)
            }
            ground.addPath(shape.cgPath)
            ground.setFillColor(CGColor(gray: 1, alpha: 1))
            ground.fillPath()
            func isInside(_ x: Int, _ y: Int) -> Bool {
                data.load(fromByteOffset: y * ground.bytesPerRow + x * 4 + 3, as: UInt8.self) > 127
            }
            // Edges that look up, followed from column to column.
            var ledges: [[(x: Int, y: Int)]] = [], open: [[(x: Int, y: Int)]] = []
            for x in 0..<ground.width {
                var tops = (1..<ground.height).filter { isInside(x, $0) && !isInside(x, $0 - 1) }
                var next: [[(x: Int, y: Int)]] = []
                for var ledge in open {
                    guard let last = ledge.last else { continue }
                    if let near = tops.min(by: { abs($0 - last.y) < abs($1 - last.y) }), abs(near - last.y) <= 4 {
                        ledge.append((x, near))
                        tops.removeAll { $0 == near }
                        next.append(ledge)
                    } else {
                        ledges.append(ledge)
                    }
                }
                open = next + tops.map { [(x, $0)] }
            }
            ledges += open
            var dice = Dice(31)
            let path = CGMutablePath()
            for ledge in ledges where ledge.count > 26 {
                let phases = (0..<3).map { _ in dice.next() * 2 * .pi }
                /// Every value the middle of its neighbours, twice: snow has no corners.
                func smooth(_ values: [Double], _ reach: Int) -> [Double] {
                    (0..<2).reduce(values) { values, _ in
                        values.indices.map { index in
                            let near = values[max(0, index - reach)...min(values.count - 1, index + reach)]
                            return near.reduce(0, +) / Double(near.count)
                        }
                    }
                }
                // On a narrow shoulder there is room for less.
                let depth = depth * min(1, 0.25 + Double(ledge.count) / 300)
                let edge = smooth(ledge.map { Double($0.y) }, 2)
                let heights = smooth(ledge.indices.map { index in
                    let (a, b) = (max(0, index - 5), min(ledge.count - 1, index + 5))
                    let slope = (edge[b] - edge[a]) / Double(max(1, b - a))
                    // It lies on the shoulders and slides off where they fall away.
                    let flat = min(1, max(0, (1 / (1 + slope * slope).squareRoot() - 0.62) / 0.34))
                    let x = Double(ledge[index].x) / 2
                    let lumps = 0.88 + 0.1 * sin(x / 11 + phases[0]) + 0.05 * sin(x / 4.7 + phases[1])
                    let end = min(1, Double(min(index, ledge.count - 1 - index)) / 20)
                    return max(0, depth * flat * lumps * (end * (2 - end)).squareRoot() - 0.4)
                }, 6)
                let upper = ledge.indices.map { index in
                    CGPoint(x: CGFloat(ledge[index].x) / scale - air, y: edge[index] / 2 - air - heights[index])
                }
                let lower = ledge.indices.reversed().map { index in
                    // Here and there it hangs over a little.
                    let hang = 0.24 + 0.12 * sin(Double(ledge[index].x) / 19 + phases[2])
                    return CGPoint(
                        x: CGFloat(ledge[index].x) / scale - air, y: edge[index] / 2 - air + heights[index] * hang)
                }
                path.addLines(between: upper + lower)
                path.closeSubpath()
            }
            // Its shadow lies on the number only, which is white as well.
            context.saveGState()
            context.addPath(shape.cgPath)
            context.clip()
            context.setShadow(
                offset: CGSize(width: 0, height: -2), blur: 6,
                color: CGColor(srgbRed: 0.2, green: 0.28, blue: 0.5, alpha: 0.5))
            context.setFillColor(CGColor(srgbRed: 0.98, green: 0.99, blue: 1, alpha: 1))
            context.addPath(path)
            context.fillPath()
            context.restoreGState()
            context.setFillColor(CGColor(srgbRed: 0.985, green: 0.99, blue: 1, alpha: 1))
            context.addPath(path)
            context.fillPath()
            // Round: a breath of blue on its underside.
            context.saveGState()
            context.addPath(path)
            context.clip()
            context.setShadow(
                offset: CGSize(width: 0, height: 3.5), blur: 7,
                color: CGColor(srgbRed: 0.6, green: 0.69, blue: 0.9, alpha: 0.6))
            let around = CGMutablePath()
            around.addRect(CGRect(x: -air - 40, y: -air - 40, width: size.width + 80, height: size.height + 80))
            around.addPath(path)
            context.addPath(around)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fillPath(using: .evenOdd)
            context.restoreGState()
            return context.makeImage()
        }
    }

    /// Drops of water on something bright. Each is a lens: dark at its upper side, bright at the lower one, with the
    /// light of the sky as a spot on it and a shadow under it.
    static func drops(_ size: CGSize, count: Int, radius: ClosedRange<Double>, seed: Int, trail: Double = 0)
        -> SkyPicture
    {
        .tile(
            "drops \(count) \(radius) \(seed) \(trail)", size: size, scale: trail == 0 ? 3 : 2,
            reach: radius.upperBound * 1.5 + 3 + trail
        ) { context in
            var dice = Dice(seed * 7919)
            func ink(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double) -> CGColor {
                CGColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
            }
            func shine(_ colors: [CGColor], _ places: [CGFloat], _ from: CGPoint, _ to: CGPoint) {
                guard let shine = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: places) else {
                    return
                }
                context.drawLinearGradient(
                    shine, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            func drop(_ x: Double, _ y: Double, _ r: Double, long: Double) {
                // Wider below than above, as its weight pulls it.
                let (top, foot) = (y - r * long, y + r * 0.95)
                let form = CGMutablePath()
                form.move(to: CGPoint(x: x, y: top))
                form.addCurve(
                    to: CGPoint(x: x, y: foot), control1: CGPoint(x: x + r * 0.95, y: top),
                    control2: CGPoint(x: x + r * 1.42, y: foot))
                form.addCurve(
                    to: CGPoint(x: x, y: top), control1: CGPoint(x: x - r * 1.42, y: foot),
                    control2: CGPoint(x: x - r * 0.95, y: top))
                context.saveGState()
                context.setShadow(
                    offset: CGSize(width: 0, height: -r * 1.1), blur: r * 2.2, color: ink(0.04, 0.16, 0.19, 0.5))
                context.setFillColor(ink(0.6, 0.72, 0.75, 1))
                context.addPath(form)
                context.fillPath()
                context.restoreGState()
                context.saveGState()
                context.addPath(form)
                context.clip()
                shine(
                    [ink(0.3, 0.45, 0.49, 1), ink(0.56, 0.7, 0.73, 1), ink(0.86, 0.95, 0.96, 1), ink(1, 1, 1, 1)],
                    [0, 0.4, 0.8, 1], CGPoint(x: x, y: top), CGPoint(x: x, y: foot))
                context.setStrokeColor(ink(0.16, 0.3, 0.34, 0.4))
                context.setLineWidth(max(0.35, r * 0.16))
                context.addPath(form)
                context.strokePath()
                context.restoreGState()
                context.setFillColor(ink(1, 1, 1, 0.96))
                context.fillEllipse(in: CGRect(x: x - r * 0.56, y: top + r * 0.42, width: r * 0.56, height: r * 0.44))
            }
            for _ in 0..<count {
                let x = dice.next() * size.width, y = dice.next() * size.height
                let r = radius.lowerBound + pow(dice.next(), 2.2) * (radius.upperBound - radius.lowerBound)
                if trail > 0 {
                    // The wet way it came, narrower the longer ago, with what it left behind.
                    let way = CGMutablePath()
                    way.move(to: CGPoint(x: x - r * 0.12, y: y - trail))
                    way.addQuadCurve(
                        to: CGPoint(x: x - r * 0.72, y: y), control: CGPoint(x: x - r * 0.5, y: y - trail * 0.4))
                    way.addLine(to: CGPoint(x: x + r * 0.72, y: y))
                    way.addQuadCurve(
                        to: CGPoint(x: x + r * 0.12, y: y - trail), control: CGPoint(x: x + r * 0.5, y: y - trail * 0.4)
                    )
                    context.saveGState()
                    context.addPath(way)
                    context.clip()
                    shine(
                        [ink(0.35, 0.5, 0.54, 0), ink(0.35, 0.5, 0.54, 0.3)], [0, 1], CGPoint(x: x, y: y - trail),
                        CGPoint(x: x, y: y))
                    context.restoreGState()
                    for share in [0.42, 0.66, 0.9] {
                        drop(x + (dice.next() - 0.5) * r * 0.5, y - trail * share, r * (0.36 - 0.2 * share), long: 1.1)
                    }
                }
                drop(x, y, r, long: trail > 0 ? 1.6 : 1.05)
            }
        }
    }
}
