import Accelerate
import CoreGraphics
import SwiftUI
import WeatherFrogKit

/// The sky in which the sun or the blue is seen, and what stands in it: from clear to partly cloudy.
///
/// One cumulus is what one looks at. Another follows it over the edge, so that there is always one on the way, and
/// smaller ones, far away, hardly move behind them. The light of all of them is painted with the sun behind their
/// upper edge on the right, where it stands in the page.
struct AirFair: Sendable {
    private(set) var clouds: [SkyDrift] = []
    /// The burning edges of the same clouds once more, for a sky with white words: only where none are.
    private(set) var silver: [SkyDrift] = []
    let fields: [SkyField]?
    /// Where high and low stand.
    let figures: [CGRect]

    /// How much of the clouds is left there.
    static let calm = 0.82

    private let weather: SkyWeather
    private let mood: AirMood
    private let tones: AirFairTones
    private let size: CGSize
    private let quiet: [CGRect], number: CGRect
    private let free: ClosedRange<CGFloat>?
    private let rim: CGFloat
    private let push: Double

    static func isFair(_ weather: SkyWeather, _ mood: AirMood) -> Bool {
        weather.cover <= .some && !weather.isFogged && [.day, .dim, .heat, .dimHeat, .night].contains(mood)
    }

    init(_ weather: SkyWeather, _ mood: AirMood, in room: SkyRoom, push: Double) {
        self.weather = weather
        self.mood = mood
        self.push = push
        size = room.size
        quiet = room.quiet
        number = room.number
        free = room.free
        rim = room.rim
        figures = quiet.filter { [rim] in $0.midY > rim * 0.5 && $0.midY < rim }
        tones = AirFairTones(mood, low: 1 - min(1, max(0, weather.sunHeight / 30)))
        fields = tones.fields
        let isSunSeen = mood != .night && weather.isDaylight
        if weather.cover > .none { ice() }
        if isSunSeen, let sun = tones.sun {
            clouds.append(light("sun", .airSun(sun), weather.cover == .none ? 740 : 660))
        }
        if weather.cover > .none { heaps() }
        if isSunSeen, weather.cover > .none, let veil = tones.veil {
            clouds.append(light("veil", .glow(veil.color, veil.strength), 260))
        }
    }

    // MARK: Light

    /// Round the sun, which stands in what the words leave free, and never so low that the frog hides it.
    private func light(_ id: String, _ picture: SkyPicture, _ width: CGFloat) -> SkyDrift {
        SkyDrift(
            id: id, picture: picture,
            frame: CGRect(x: sun.x - width / 2, y: sun.y - width / 2, width: width, height: width),
            repeats: [])
    }

    private var sun: CGPoint {
        // Beside the end of what is free, and more to the left in the morning.
        let beside = end - size.width * 0.09
        // Low, it stands on the peak of the great cloud, wherever the rim is.
        let low = weather.cover == .none ? rim * 0.46 : rim - 195
        let place = CGPoint(
            x: end - size.width * (0.2 - 0.12 * weather.sunSide), y: low - rim * 0.24 * min(1, weather.sunHeight / 45))
        // A long number pushes its ring over there.
        if place.y > number.minY - 20, place.x < number.maxX + 44 { return CGPoint(x: beside, y: place.y) }
        // White words would drown in it. It stands under them then, beside the ring.
        guard mood == .dim, let foot = quiet.filter({
            $0.maxX > place.x - 70 && $0.minY < place.y && $0.maxY > place.y - 50
        }).map(\.maxY).max() else { return place }
        return CGPoint(x: beside, y: foot + 62)
    }

    // MARK: Clouds

    /// - Parameters:
    ///   - speed: a share of the wind's. What is far away goes slower.
    ///   - period: from one of them to the next.
    private func cloud(
        _ id: String, _ asset: String, _ lights: AirLights, _ frame: CGRect, speed: Double, period: CGFloat,
        opacity: Double = 1
    ) -> SkyDrift {
        SkyDrift(
            id: id, picture: .air(asset, lights), frame: frame, period: CGSize(width: period, height: 0),
            speed: CGVector(dx: push * speed, dy: 0), opacity: opacity)
    }

    /// Thin ice, very high.
    private mutating func ice() {
        clouds.append(cloud(
            "ice", "SkyAirCirrus", tones.ice, CGRect(x: 236, y: -34, width: 480, height: 192), speed: 0.12, period: 760,
            opacity: tones.iceOpacity))
    }

    /// Where what is free ends.
    private var end: CGFloat { free?.upperBound ?? size.width }

    /// Where the clouds begin: under the sun, and beside high and low, which a long number pushes over there. A part of
    /// them is seen in any case.
    private var start: CGFloat {
        min(end - 84, free?.lowerBound ?? max(215 + 0.8 * (size.width - 402), (figures.map(\.maxX).max() ?? 0) + 2))
    }

    private mutating func heaps() {
        let start = start
        clouds.append(cloud(
            "far row", "SkyAirCumuliFar", tones.far, CGRect(x: -30, y: rim - 68, width: 440, height: 88),
            speed: 0.05, period: 470, opacity: 0.9))
        // It stands whole beside high and low, or as near to the edge as it can.
        let width = min(158, (end - start) / 0.84)
        let small = CGRect(x: start - 0.05 * width, y: rim - 95 - 0.5 * width, width: width, height: 0.68 * width)
        guard weather.cover > .few else {
            clouds.append(cloud(
                "small", "SkyAirCumulusSmall", tones.near, small.offsetBy(dx: 14, dy: 0), speed: 0.2, period: 490))
            shine(["small": "SkyAirCumulusSmall"])
            return
        }
        // Behind the great one, and seen when that has gone on. It only sways, so it never comes to the number, and
        // its edges may burn in the same picture: over the others they would show through the great one.
        clouds.append(SkyDrift(
            id: "small", picture: .air("SkyAirCumulusSmall", tones.middle), frame: small, repeats: [],
            sway: SkySway(width: 10, period: 420)))
        clouds.append(cloud(
            "second", "SkyAirCumulusWide", tones.near, CGRect(x: start - 505, y: rim - 208, width: 300, height: 167),
            speed: 0.3, period: 752))
        clouds.append(cloud(
            "great", "SkyAirCumulus", tones.near, CGRect(x: start - 12, y: rim - 200, width: 207, height: 149),
            speed: 0.3, period: 752))
        shine(["second": "SkyAirCumulusWide", "great": "SkyAirCumulus"])
    }

    private mutating func shine(_ assets: [String: String]) {
        guard let light = tones.silver else { return }
        silver = clouds.compactMap { cloud in
            guard let asset = assets[cloud.id] else { return nil }
            var edge = cloud
            edge.picture = .airSilver(asset, light)
            return edge
        }
    }
}

/// The colours of such a sky.
struct AirFairTones: Sendable {
    /// The disc and its fringe, the light around it, and the beams.
    struct Sun: Sendable, Hashable {
        var disc, fringe, air: UInt32
        var near, wide, beams: Double
    }

    var fields: [SkyField]?
    var near, middle, far, ice: AirLights
    var iceOpacity = 0.28
    var sun: Sun?
    /// Of the edges, where they may not belong to `near` because white words would drown in them.
    var silver: AirTones.Light?
    /// Over the clouds beside the sun: what is thin glows there.
    var veil: AirTones.Light?

    /// - Parameter low: from 0, the sun is high, to 1, it stands at the horizon.
    init(_ mood: AirMood, low: Double) {
        switch mood {
        case .night:
            near = AirLights(0x0f1730, sun: 0x2a3654, open: 0x12141c, back: 0x101624)
            middle = AirLights(0x151b38, sun: 0x222c48, open: 0x10121a, back: 0x0c1018)
            far = AirLights(0x241f38, sun: 0x262640, open: 0x18141c, back: 0x080810)
            ice = AirLights(0x5a688c, sun: 0, open: 0, back: 0)
            iceOpacity = 0.18
        case .dim:
            near = AirLights(0x2e608e, sun: 0x25272c, open: 0x0a0c12, back: 0)
            middle = AirLights(0x2e608e, sun: 0x25272c, open: 0x0a0c12, back: 0x8c6c40)
            far = AirLights(0x3f74a4, sun: 0x24262a, open: 0x080a0c, back: 0)
            ice = AirLights(0x9cc0e0, sun: 0, open: 0, back: 0)
            iceOpacity = 0.18
            fields = [
                SkyField(x: 0, y: 0, 0x155aa8, width: 0.42, height: 0.36),
                SkyField(x: 1, y: 0, 0x0c418c, width: 0.42, height: 0.36),
                SkyField(x: 0.5, y: 0.45, 0x1c66b2, width: 0.5, height: 0.26),
                SkyField(x: 1.05, y: 0.5, 0x1d68b4, width: 0.4, height: 0.26),
                SkyField(x: 0, y: 0.85, 0x3079b6, width: 0.4, height: 0.24),
                SkyField(x: 0.5, y: 1.08, Self.mixed(0x5a9ccc, 0xc8b49c, low * 0.3), width: 0.6, height: 0.14),
            ]
            sun = Sun(disc: 0xfffcf4, fringe: 0xffecc8, air: 0xb8dcf8, near: 0.86, wide: 0.34, beams: 0.26)
            silver = AirTones.Light(color: 0xfff2d8, strength: 0.95)
            veil = AirTones.Light(color: 0xffe6ba, strength: 0.22)
        default:
            near = AirLights(0x9ebadb, sun: Self.mixed(0x585040, 0x604c30, low), open: 0x141618, back: 0x5a4c34)
            middle = AirLights(0xa4c0de, sun: 0x443a2c, open: 0x101214, back: 0x241e14)
            far = AirLights(0xb3cde6, sun: 0x3c342a, open: 0x0c0c0c, back: 0x100c08)
            ice = AirLights(0xffffff, sun: 0, open: 0, back: 0)
            if mood == .day {
                fields = [
                    SkyField(x: 0, y: 0, 0x6db1f0, width: 0.42, height: 0.34),
                    SkyField(x: 1, y: 0, 0x3289e2, width: 0.44, height: 0.36),
                    SkyField(x: 0.4, y: 0.45, 0x8ec9f8, width: 0.5, height: 0.24),
                    SkyField(x: 1.05, y: 0.45, 0x6cb6f4, width: 0.4, height: 0.24),
                    SkyField(x: 0, y: 0.82, 0xcdebfc, width: 0.5, height: 0.2),
                    SkyField(x: 1, y: 0.85, 0xc2e5fb, width: 0.5, height: 0.2),
                    SkyField(x: 0.5, y: 1.1, Self.mixed(0xe6f5fd, 0xfff4e0, low), width: 0.8, height: 0.11),
                ]
                sun = Sun(disc: 0xffffff, fringe: 0xfffcee, air: 0xffffff, near: 1.1, wide: 0.46, beams: 0.5)
                veil = AirTones.Light(color: 0xfffefa, strength: 0.3)
            } else {
                if mood == .heat {
                    fields = [
                        SkyField(x: 0, y: 0, 0xffe09a, width: 0.4, height: 0.34),
                        SkyField(x: 1, y: 0, 0xffcf66, width: 0.4, height: 0.34),
                        SkyField(x: 0.5, y: 0.45, 0xffdd8e, width: 0.5, height: 0.26),
                        SkyField(x: 0, y: 0.75, 0xffe39c, width: 0.4, height: 0.24),
                        SkyField(x: 1, y: 0.7, 0xffd87c, width: 0.4, height: 0.24),
                        SkyField(x: 0.5, y: 1.08, 0xfff6d4, width: 0.8, height: 0.16),
                    ]
                }
                sun = Sun(disc: 0xffffff, fringe: 0xfffdee, air: 0xfffbe4, near: 1.3, wide: 0.85, beams: 0.5)
            }
        }
    }

    /// So much of the second colour in the first.
    private static func mixed(_ one: UInt32, _ other: UInt32, _ share: Double) -> UInt32 {
        [16, 8, 0].reduce(0) { sum, shift in
            let (from, to) = (Double(one >> shift & 0xff), Double(other >> shift & 0xff))
            return sum | UInt32((from + (to - from) * share).rounded()) << shift
        }
    }
}

extension SkyPicture {
    /// Only what shines through a cloud of `Tools/sky/air` from behind, in one colour.
    static func airSilver(_ asset: String, _ light: AirTones.Light) -> SkyPicture {
        SkyPicture(name: "silver \(asset) \(light)") {
            guard let image = SkyStock.asset(asset),
                  let context = SkyStock.canvas(CGSize(width: image.width, height: image.height)),
                  let data = context.data
            else { return nil }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            var pixels = vImage_Buffer(
                data: data, height: vImagePixelCount(context.height), width: vImagePixelCount(context.width),
                rowBytes: context.bytesPerRow)
            // In memory blue, green, red and alpha. Blue is that light, and becomes all four.
            let shares = [0, 8, 16].map { Double(light.color >> UInt32($0) & 0xff) / 255 } + [1]
            let matrix = shares.map { Int16(($0 * light.strength * 256).rounded()) } + [Int16](repeating: 0, count: 12)
            vImageMatrixMultiply_ARGB8888(&pixels, &pixels, matrix, 256, nil, nil, vImage_Flags(kvImageNoFlags))
            return context.makeImage()
        }
    }

    /// The sun as it blinds: a small white disc without a line around it and as soft as the clouds, a warm fringe, its
    /// light in the air, and a few broad beams, of which hardly two are alike.
    static func airSun(_ sun: AirFairTones.Sun) -> SkyPicture {
        SkyPicture(name: "air sun \(sun)") {
            let side = 640
            guard let context = SkyStock.canvas(CGSize(width: side, height: side)), let data = context.data
            else { return nil }
            var dice = Dice(29)
            let beams = (0..<6).map { index in
                (angle: (Double(index) + 0.8 * dice.next()) / 6 * 2 * .pi, length: 0.55 + 0.45 * dice.next(),
                 narrow: 24 + 130 * dice.next(), light: 0.2 + 0.8 * dice.next())
            }
            func channel(_ hex: UInt32, _ index: Int) -> Double { Double(hex >> UInt32(index * 8) & 0xff) / 255 }
            for row in 0..<side {
                let line = data.advanced(by: row * context.bytesPerRow).assumingMemoryBound(to: UInt8.self)
                for column in 0..<side {
                    let x = (Double(column) + 0.5) / Double(side) * 2 - 1
                    let y = (Double(row) + 0.5) / Double(side) * 2 - 1
                    let far = hypot(x, y), angle = atan2(y, x)
                    guard far < 1 else { continue }
                    let end = pow(1 - far, 2)
                    let disc = exp(-pow(far / 0.037, 3))
                    let fringe = min(1, sun.near * (0.65 * exp(-pow(far / 0.055, 1.1)) + 0.45 * exp(-far / 0.12)) * end)
                    let beam = beams.reduce(0) { sum, beam in
                        let along = cos(angle - beam.angle)
                        guard along > 0 else { return sum }
                        return sum + beam.light * pow(along, beam.narrow) * max(0, 1 - far / beam.length)
                    }
                    let air = min(1, (sun.wide * exp(-far / 0.33) + sun.beams * beam * min(1, far / 0.16)) * end)
                    var alpha = air
                    var color = (0..<3).map { channel(sun.air, $0) * air }
                    for (light, hex) in [(fringe, sun.fringe), (disc, sun.disc)] {
                        alpha = light + alpha * (1 - light)
                        color = (0..<3).map { channel(hex, $0) * light + color[$0] * (1 - light) }
                    }
                    let cover = min(255, (alpha * 255 + dice.next()).rounded(.down))
                    for index in 0..<3 {
                        line[column * 4 + index] = UInt8(min(cover, (color[index] * 255 + dice.next()).rounded(.down)))
                    }
                    line[column * 4 + 3] = UInt8(cover)
                }
            }
            return context.makeImage()
        }
    }
}
