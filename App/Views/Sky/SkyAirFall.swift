import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// Rain in three depths: the far one fine and dense, the near one long, quick and out of focus. Drizzle is another
/// thing: fine as dust, slow, and never a streak.
enum AirRain {
    /// To the right for each point down.
    static func slant(_ wind: Double) -> Double { wind * 0.55 }

    private struct Depth {
        var size: CGSize, count: Double, length: ClosedRange<Double>, width, speed: Double, light: ClosedRange<Double>
    }
    private static let drizzle = [
        Depth(
            size: CGSize(width: 210, height: 240), count: 520, length: 1.2...3, width: 0.75, speed: 62,
            light: 0.2...0.42),
        Depth(
            size: CGSize(width: 270, height: 310), count: 230, length: 2.5...5, width: 0.95, speed: 96,
            light: 0.26...0.58),
    ]
    private static let rain = [
        Depth(
            size: CGSize(width: 220, height: 300), count: 210, length: 10...22, width: 0.65, speed: 480,
            light: 0.14...0.34),
        Depth(
            size: CGSize(width: 290, height: 400), count: 80, length: 28...58, width: 1.15, speed: 800,
            light: 0.24...0.55),
        Depth(
            size: CGSize(width: 390, height: 560), count: 17, length: 80...150, width: 2.4, speed: 1250,
            light: 0.12...0.26),
    ]

    static func drifts(strength: Double, wind: Double, depths: Int = 3) -> [SkyDrift] {
        let isDrizzle = strength <= 0.25 && depths == 3,
            // Heavy rain pours: more of it, in longer streaks.
            pour = isDrizzle ? 0 : min(1, max(0, strength - 0.5) / 0.3),
            thick = isDrizzle ? 0.6 + 1.6 * strength : (0.25 + 1.25 * strength) * (1 + pour)
        return (isDrizzle ? drizzle : Array(rain.prefix(depths))).enumerated().map { index, depth in
            let tile = RainTile(
                size: depth.size, count: Int(depth.count * thick),
                length: depth.length.lowerBound...depth.length.upperBound * (1 + 0.6 * pour),
                width: depth.width * (1 + 0.2 * pour), light: depth.light, slant: slant(wind),
                color: LinearColor(hex: 0xe2eef2), seed: 7 + index)
            return SkyDrift(
                id: "rain \(isDrizzle) \(index)", picture: tile.picture, frame: CGRect(origin: .zero, size: tile.size),
                repeats: .both, speed: CGVector(dx: depth.speed * tile.slant, dy: depth.speed))
        }
    }
}

/// Snow in four depths: fine far away, clumps of crystals in the middle, soft and large before the eye.
enum AirSnow {
    private struct Depth {
        var size: CGSize, count: Double, radius: ClosedRange<Double>, blur, speed, sway: Double,
            light: ClosedRange<Double>
    }
    private static let depths = [
        Depth(
            size: CGSize(width: 240, height: 280), count: 240, radius: 0.5...1.05, blur: 0.6, speed: 17, sway: 3,
            light: 0.18...0.34),
        Depth(
            size: CGSize(width: 300, height: 360), count: 84, radius: 1.4...2.5, blur: 0.65, speed: 30, sway: 7,
            light: 0.6...0.95),
        Depth(
            size: CGSize(width: 370, height: 440), count: 32, radius: 3...5.2, blur: 0.72, speed: 48, sway: 12,
            light: 0.75...1),
        Depth(
            size: CGSize(width: 430, height: 580), count: 8, radius: 9...16, blur: 0.9, speed: 78, sway: 20,
            light: 0.16...0.3),
    ]

    /// From 0 to 1 where heavy snow begins and more comes than its strength alone would say.
    static func pour(_ strength: Double) -> Double { min(1, max(0, strength - 0.55) / 0.2) }

    static func drifts(strength: Double, wind: Double) -> [SkyDrift] {
        depths.enumerated().map { index, depth in
            // Most of all in the middle: before the eye there is room for few.
            let more = 1 + [1.6, 2.4, 2.2, 0.5][index] * pour(strength)
            return drift(
                "snow \(index)", depth, share: (0.45 + strength) * more, wind: wind, faster: 1, long: 1,
                seed: 17 + index)
        }
    }

    /// Flakes on the way to be drops: longer than wide, and quick.
    static func wet(strength: Double, wind: Double) -> [SkyDrift] {
        depths[1...2].enumerated().map { index, depth in
            drift(
                "wet snow \(index)", depth, share: 0.35 + 0.7 * strength, wind: wind, faster: 4.5, long: 1.45,
                seed: 61 + index)
        }
    }

    private static func drift(
        _ id: String, _ depth: Depth, share: Double, wind: Double, faster: Double, long: Double, seed: Int
    ) -> SkyDrift {
        SkyDrift(
            id: id, picture: .flakes(
                depth.size, count: Int(depth.count * share), radius: depth.radius, light: depth.light, blur: depth.blur,
                long: long, seed: seed),
            frame: CGRect(origin: .zero, size: depth.size), repeats: .both,
            speed: CGVector(
                dx: depth.speed * faster * (wind * (long > 1 ? 0.7 : 1.6) - 0.12), dy: depth.speed * faster),
            sway: SkySway(width: depth.sway * (1 - 0.7 * abs(wind)) / faster, period: 9))
    }
}

/// Balls of ice, each with a lit and a dark side and the blur of its way behind it.
enum AirHail {
    static func drifts(strength: Double, wind: Double) -> [SkyDrift] {
        struct Depth { var size: CGSize, count: Double, radius: ClosedRange<Double>, trail, speed, light: Double }
        let slant = AirRain.slant(wind) * 0.7, thick = 0.5 + strength
        return [
            Depth(
                size: CGSize(width: 230, height: 310), count: 62, radius: 0.8...1.4, trail: 9, speed: 460, light: 0.7),
            Depth(
                size: CGSize(width: 310, height: 410), count: 30, radius: 1.8...3, trail: 13, speed: 700, light: 0.95),
            Depth(
                size: CGSize(width: 400, height: 560), count: 7, radius: 3.8...5.4, trail: 24, speed: 1020, light: 0.8),
        ].enumerated().map { index, depth in
            SkyDrift(
                id: "hail \(index)", picture: .hail(
                    depth.size, count: Int(depth.count * thick), radius: depth.radius, trail: depth.trail, slant: slant,
                    light: depth.light, seed: 83 + index),
                frame: CGRect(origin: .zero, size: depth.size), repeats: .both,
                speed: CGVector(dx: depth.speed * slant, dy: depth.speed))
        }
    }
}

/// Drops that burst on the edge of the sheet: a dome, a crown, and its beads, one picture after the other.
struct AirSplashes: View {
    let scene: SkyScene

    nonisolated private static let height: CGFloat = 40

    var body: some View {
        SkyLayers(
            drifts: Self.drifts(scene.weather, width: scene.stage.size.width), isCovered: scene.isCovered)
            .frame(width: scene.stage.size.width, height: Self.height)
            .follows { [motion = scene.motion] in Pose(y: motion.rim($0) - Self.height + 4) }
    }

    /// - Parameter seed: another one for other places.
    static func drifts(_ weather: SkyWeather, width: CGFloat, seed: Int = 0) -> [SkyDrift] {
        let size = CGSize(width: width, height: height)
        let isDrizzle = weather.strength <= 0.25
        let sites = max(1, Int(Double(size.width) / 402 * (isDrizzle ? 3 : 2 + 3 * weather.strength)))
        return (0..<6).flatMap { group -> [SkyDrift] in
            // Nobody sees them come back at the same places when every group has a time of its own.
            let period = (isDrizzle ? 1.5 : 0.85) + 0.13 * Double(group), start = 0.09 * Double(group)
            return (0..<3).map { stage in
                let from = start + [0, 0.05, 0.16][stage], length = [0.09, 0.19, 0.26][stage]
                return SkyDrift(
                    id: "splash \(group) \(stage)",
                    picture: .splash(
                        size, sites: sites, stage: stage, seed: 40 + seed + group, scale: isDrizzle ? 0.5 : 0.85),
                    frame: CGRect(origin: .zero, size: size), repeats: [],
                    pulse: SkyPulse(
                        beats: [
                            .init(time: from, light: 0), .init(time: from + 0.03, light: 1),
                            .init(time: from + length, light: 0),
                        ],
                        period: period, still: stage == group % 3 ? 0.9 : 0))
            }
        }
    }
}

extension SkyPicture {
    /// Drops at one moment of their bursting on the lower edge of the picture.
    static func splash(_ size: CGSize, sites: Int, stage: Int, seed: Int, scale: Double) -> SkyPicture {
        .tile("splash \(sites) \(stage) \(seed) \(scale)", size: size, reach: 0) { context in
            var dice = Dice(seed * 7919)
            let foot = size.height - 4
            func ink(_ light: Double) -> CGColor { CGColor(srgbRed: 0.94, green: 0.98, blue: 1, alpha: light) }
            for _ in 0..<sites {
                let x = 42 + dice.next() * (size.width - 84), big = scale * (0.7 + 0.7 * dice.next())
                let y = foot + Stage.edge(at: x, width: size.width)
                // The ring it leaves on the edge, seen from the side.
                let ring = [3.5, 7, 11][stage] * big
                context.setStrokeColor(ink([0.6, 0.45, 0.22][stage]))
                context.setLineWidth(0.8)
                context.strokeEllipse(in: CGRect(x: x - ring, y: y - ring * 0.16, width: 2 * ring, height: ring * 0.32))
                if stage == 0 {
                    context.setFillColor(ink(0.85))
                    context.fillEllipse(
                        in: CGRect(x: x - 1.6 * big, y: y - 3 * big, width: 3.2 * big, height: 3.4 * big))
                }
                let spikes = stage == 0 ? 4 : 7
                for index in 0..<spikes {
                    let lean = (Double(index) + 0.5) / Double(spikes) * 2 - 1 + (dice.next() - 0.5) * 0.2
                    let up = (0.6 + 0.8 * dice.next()) * (1 - 0.45 * lean * lean)
                    let (far, high) = [(3.0, 4.0), (8.5, 9.5), (14.5, 12.5)][stage]
                    let tip = CGPoint(x: x + lean * far * big, y: y - up * high * big)
                    if stage < 2 {
                        // Threads of water from the crown up to its beads.
                        context.setStrokeColor(ink(stage == 0 ? 0.6 : 0.4))
                        context.setLineWidth(0.9 * big)
                        context.move(to: CGPoint(x: x + lean * far * 0.45 * big, y: y - 0.5))
                        context.addQuadCurve(
                            to: tip, control: CGPoint(x: x + lean * far * 0.6 * big, y: tip.y + up * 3 * big))
                        context.strokePath()
                    }
                    let bead = [0.7, 1.0, 0.75][stage] * big * (0.6 + 0.7 * dice.next())
                    context.setFillColor(ink([0.8, 0.95, 0.7][stage]))
                    context.fillEllipse(in: CGRect(x: tip.x - bead, y: tip.y - bead, width: 2 * bead, height: 2 * bead))
                }
            }
        }
    }

    /// Shafts of rain hanging from a cloud, without a seam at the sides.
    static func curtain(_ hex: UInt32, _ light: Double, slant: Double) -> SkyPicture {
        SkyPicture(name: "curtain \(hex) \(light) \(slant)") {
            guard let context = SkyStock.canvas(CGSize(width: 620, height: 300)), let data = context.data
            else { return nil }
            var dice = Dice(23)
            let waves = (0..<16).map { _ in
                let turns = (1 + dice.next() * 26).rounded()
                return (turns: turns, phase: dice.next() * 2 * .pi, share: 1 / turns.squareRoot())
            }
            for row in 0..<300 {
                let line = data.advanced(by: row * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
                let y = Double(row) / 300, edge = pow(sin(min(1, y * 1.5) * .pi / 2), 2)
                for column in 0..<620 {
                    let x = (Double(column) - Double(row) * 1.2 * slant) / 620 * 2 * .pi
                    let shaft = waves.reduce(0) { $0 + $1.share * sin(x * $1.turns + $1.phase) } / 2.6
                    let part = min(1, max(0, light * edge * (0.5 + 0.5 * shaft)))
                    let alpha = (part * 255 + dice.next()).rounded(.down)
                    for channel in 0..<3 {
                        let color = Double(hex >> UInt32(channel * 8) & 0xff) / 255
                        line[column * 4 + channel] = UInt8(min(alpha, (color * alpha + dice.next()).rounded(.down)))
                    }
                    line[column * 4 + 3] = UInt8(min(255, alpha))
                }
            }
            return context.makeImage()
        }
    }

    /// Crystals that hold together in loose clumps, no two alike, as large flakes do.
    static func flakes(
        _ size: CGSize, count: Int, radius: ClosedRange<Double>, light: ClosedRange<Double>, blur: Double, long: Double,
        seed: Int
    ) -> SkyPicture {
        .tile(
            "flakes \(count) \(radius) \(light) \(blur) \(long) \(seed)", size: size,
            reach: radius.upperBound * 1.8 * long
        ) { context in
            var dice = Dice(seed * 7919)
            for _ in 0..<count {
                let middle = CGPoint(x: dice.next() * size.width, y: dice.next() * size.height)
                let r = radius.lowerBound + pow(dice.next(), 1.6) * (radius.upperBound - radius.lowerBound)
                let light = light.lowerBound + dice.next() * (light.upperBound - light.lowerBound)
                let parts = r < 1.2 || blur > 0.8 ? 1 : 5
                context.saveGState()
                context.translateBy(x: middle.x, y: middle.y)
                context.scaleBy(x: 1, y: long)
                for part in 0..<parts {
                    let turn = (Double(part) + 0.7 * dice.next()) / Double(parts) * 2 * .pi
                    let out = parts == 1 ? 0 : r * (0.12 + 0.3 * dice.next()),
                        small = parts == 1 ? r : r * (0.55 + 0.4 * dice.next())
                    let at = CGPoint(x: cos(turn) * out, y: sin(turn) * out)
                    func ink(_ share: Double) -> CGColor {
                        CGColor(srgbRed: 0.97, green: 0.985, blue: 1, alpha: light * share * (parts == 1 ? 1 : 0.6))
                    }
                    guard let shine = CGGradient(
                            colorsSpace: nil, colors: [ink(1), ink(0.9), ink(0)] as CFArray,
                            locations: [0, 1 - blur, 1])
                    else { continue }
                    context.drawRadialGradient(
                        shine, startCenter: at, startRadius: 0, endCenter: at, endRadius: small, options: [])
                }
                context.restoreGState()
            }
        }
    }

    static func hail(
        _ size: CGSize, count: Int, radius: ClosedRange<Double>, trail: Double, slant: Double, light: Double, seed: Int
    ) -> SkyPicture {
        .tile("hail \(count) \(radius) \(slant) \(seed)", size: size, reach: trail + radius.upperBound + 2) { context in
            var dice = Dice(seed * 7919)
            for _ in 0..<count {
                let x = dice.next() * size.width, y = dice.next() * size.height
                let r = radius.lowerBound + dice.next() * (radius.upperBound - radius.lowerBound)
                let start = CGPoint(x: x - trail * slant, y: y - trail), end = CGPoint(x: x, y: y)
                context.saveGState()
                context.move(to: start)
                context.addLine(to: end)
                context.setLineWidth(1.5 * r)
                context.replacePathWithStrokedPath()
                context.clip()
                if let way = CGGradient(
                    colorsSpace: nil, colors: [
                        CGColor(srgbRed: 0.9, green: 0.96, blue: 1, alpha: 0),
                        CGColor(srgbRed: 0.9, green: 0.96, blue: 1, alpha: 0.34 * light),
                    ] as CFArray, locations: nil) {
                    context.drawLinearGradient(way, start: start, end: end, options: [])
                }
                context.restoreGState()
                context.saveGState()
                context.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                context.clip()
                if let ice = CGGradient(
                    colorsSpace: nil, colors: [
                        CGColor(srgbRed: 1, green: 1, blue: 1, alpha: light),
                        CGColor(srgbRed: 0.86, green: 0.93, blue: 0.97, alpha: light),
                        CGColor(srgbRed: 0.5, green: 0.62, blue: 0.7, alpha: light),
                    ] as CFArray, locations: [0, 0.55, 1]) {
                    context.drawRadialGradient(
                        ice, startCenter: CGPoint(x: x - r * 0.35, y: y - r * 0.4), startRadius: 0, endCenter: end,
                        endRadius: r * 1.15, options: .drawsAfterEndLocation)
                }
                context.restoreGState()
            }
        }
    }

    /// Lightning from the upper edge down, split over and over in ever smaller bends: a white core, thinner towards
    /// its ends, and its light in the air.
    static func bolt(seed: Int) -> SkyPicture {
        .tile("bolt \(seed)", size: CGSize(width: 130, height: 280), scale: 3, reach: 0) { context in
            var dice = Dice(seed)
            func bent(_ from: CGPoint, _ to: CGPoint, _ sway: Double) -> [CGPoint] {
                guard sway > 1.2 else { return [to] }
                let middle = CGPoint(
                    x: (from.x + to.x) / 2 + (dice.next() - 0.5) * sway,
                    y: (from.y + to.y) / 2 + (dice.next() - 0.5) * sway * 0.35)
                return bent(from, middle, sway * 0.54) + bent(middle, to, sway * 0.54)
            }
            func strike(_ points: [CGPoint], _ widths: ClosedRange<Double>, _ light: Double) {
                context.saveGState()
                context.setLineCap(.round)
                context.setLineJoin(.round)
                context.setLineWidth(widths.lowerBound)
                context.setStrokeColor(CGColor(srgbRed: 0.8, green: 0.86, blue: 1, alpha: light))
                for (blur, share) in [(60.0, 0.9), (24, 1), (9, 1)] {
                    context.setShadow(
                        offset: .zero, blur: blur,
                        color: CGColor(srgbRed: 0.55, green: 0.64, blue: 1, alpha: light * share))
                    context.addLines(between: points)
                    context.strokePath()
                }
                context.setShadow(offset: .zero, blur: 0, color: nil)
                context.setStrokeColor(CGColor(srgbRed: 0.98, green: 0.99, blue: 1, alpha: light))
                for index in 1..<max(2, points.count) where index < points.count {
                    let way = Double(index) / Double(points.count)
                    context.setLineWidth(widths.upperBound + (widths.lowerBound - widths.upperBound) * way)
                    context.move(to: points[index - 1])
                    context.addLine(to: points[index])
                    context.strokePath()
                }
                context.restoreGState()
            }
            let start = CGPoint(x: 78, y: -4)
            let stem = [start] + bent(start, CGPoint(x: 56, y: 276), 62)
            for (share, side) in [(0.2, -1.0), (0.38, 1), (0.52, -1), (0.68, 1)] {
                let from = stem[Int(Double(stem.count) * share)]
                let to = CGPoint(x: from.x + side * (18 + 22 * dice.next()), y: from.y + 34 + 42 * dice.next())
                strike([from] + bent(from, to, 20), 0.4...1.2, 0.75)
            }
            strike(stem, 1.5...3.1, 1)
            // It comes out of the cloud.
            context.setBlendMode(.destinationIn)
            if let veil = CGGradient(
                colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 1)] as CFArray,
                locations: nil) {
                context.drawLinearGradient(
                    veil, start: .zero, end: CGPoint(x: 0, y: 46),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
        }
    }
}

/// A field of stars, most of them faint, and a few that twinkle.
struct AirStars: Sendable {
    static let size = CGSize(width: 460, height: 420)
    /// The ones that stand, and two handfuls that twinkle in turn.
    static let all = [
        AirStars(count: 420, seed: 5, pulse: nil), AirStars(count: 9, seed: 71, pulse: twinkle(5.3)),
        AirStars(count: 9, seed: 97, pulse: twinkle(7.9)),
    ]

    var count, seed: Int
    var pulse: SkyPulse?

    private static func twinkle(_ period: Double) -> SkyPulse {
        SkyPulse(
            beats: [(0.0, 1.0), (0.3, 0.55), (0.45, 0.95), (0.7, 0.35)].map { .init(time: $0.0 * period, light: $0.1) },
            period: period, still: 0.9)
    }

    var picture: SkyPicture {
        .tile("stars \(count) \(seed)", size: Self.size, reach: 4) {
            [count, seed, isTwinkling = pulse != nil] context in
            if !isTwinkling { Self.dust(in: context) }
            var dice = Dice(seed)
            for _ in 0..<count {
                let place = CGPoint(x: dice.next() * Self.size.width, y: pow(dice.next(), 1.25) * Self.size.height)
                // Many faint ones for each bright one, and all of them sink into the air above the land.
                let bright = isTwinkling ? 0.75 + 0.25 * dice.next() : pow(dice.next(), 5)
                let air = max(0, 1 - pow(place.y / Self.size.height, 2.2) * 1.3)
                let radius = 0.35 + 0.85 * bright, light = (0.22 + 0.78 * bright) * air, warm = dice.next()
                let color = [1 - 0.16 * warm, 0.94, 0.84 + 0.16 * warm]
                func disc(_ radius: Double, _ light: Double) {
                    context.setFillColor(CGColor(srgbRed: color[0], green: color[1], blue: color[2], alpha: light))
                    context.fillEllipse(in: CGRect(
                        x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius))
                }
                if bright > 0.6 { disc(radius * 3, light * 0.07); disc(radius * 1.9, light * 0.16) }
                disc(radius, light)
            }
        }
    }

    /// Somewhere in the band, which is bent so that it repeats.
    private static func place(_ wide: Double, _ dice: inout Dice) -> CGPoint {
        let x = dice.next() * size.width
        // Three throws together lie thick in the middle.
        let off = (dice.next() + dice.next() + dice.next() - 1.5) * wide
        return CGPoint(x: x, y: size.height * 0.3 + 62 * sin((x / size.width + 0.12) * 2 * .pi) + off)
    }

    /// The glow of all the stars too faint to be told apart. It is soft, so one pixel for a point is enough.
    static let band = SkyPicture.tile("milky way", size: size, scale: 1, reach: 0) { context in
        var dice = Dice(29)
        for _ in 0..<150 {
            let at = place(70, &dice), radius = 14 + 30 * dice.next()
            guard at.x > radius, at.x < size.width - radius, let glow = CGGradient(
                colorsSpace: nil, colors: [
                        CGColor(srgbRed: 0.62, green: 0.66, blue: 0.95, alpha: 0.028),
                        CGColor(srgbRed: 0.62, green: 0.66, blue: 0.95, alpha: 0),
                ] as CFArray, locations: nil) else { continue }
            context.drawRadialGradient(
                glow, startCenter: at, startRadius: 0, endCenter: at, endRadius: radius, options: [])
        }
    }

    /// The faintest that are still points. They lie among the other stars and not in the band, for beside words they
    /// have to thin out too.
    private static func dust(in context: CGContext) {
        var dice = Dice(31)
        for _ in 0..<1500 {
            let at = place(105, &dice), radius = 0.22 + 0.3 * dice.next()
            context.setFillColor(CGColor(srgbRed: 0.88, green: 0.9, blue: 1, alpha: 0.1 + 0.35 * pow(dice.next(), 3)))
            context.fillEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
        }
    }
}
