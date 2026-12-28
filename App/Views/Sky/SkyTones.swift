import CoreGraphics
import WeatherFrogKit

/// The colours of a sky from its top down to the land, as they are on the whole: those of a closed cover with its haze,
/// or of the blue without the clouds that stand in it. To be asked without a page, for skies that are no picture.
struct SkyTones: Sendable, Hashable {
    /// Evenly spread, the first at the top, the last at the rim.
    let stops: [LinearColor]
    /// What lies behind the clouds, for a sky that has some: the open sky, not only from the top down.
    let fields: [SkyField]

    private static let count = 13

    init(_ weather: SkyWeather, isDark: Bool) {
        // As high as on most phones. The colours hardly depend on it.
        let room = SkyRoom(size: CGSize(width: 402, height: 460), rim: 400)
        let sky = AirSky(weather, in: room, isDark: isDark)
        fields = sky.fields
        stops = Self.stops(sky.fields, under: sky.clouds, rim: room.rim)
    }

    /// The colours of an open sky with these clouds before it.
    static func stops(_ fields: [SkyField], under clouds: [SkyDrift], rim: CGFloat) -> [LinearColor] {
        // Lightning goes, and is nobody's colour.
        let covers = clouds.filter { $0.pulse == nil && $0.picture.tone != nil }
        return (0..<count).map { index in
            let down = Double(index) / Double(count - 1)
            var light = (0...4).reduce(SkyTone()) { sum, x in
                sum + SkyTone(SkyField.light(of: fields, x: Double(x) / 4, y: down)) * 0.2
            }
            for cover in covers {
                let share = (down * rim - cover.frame.minY) / cover.frame.height
                guard (0...1).contains(share), let tone = cover.picture.tone?(share) else { continue }
                light = tone * cover.opacity + light * (1 - tone.cover * cover.opacity)
            }
            return light.color
        }
    }

    /// - Parameter down: 0 at the top of the sky, 1 at the rim. Beyond them it stays as it is there.
    func light(down: Double) -> LinearColor {
        let place = min(1, max(0, down)) * Double(stops.count - 1)
        let index = min(stops.count - 2, Int(place)), share = place - Double(index)
        return (SkyTone(stops[index]) * (1 - share) + SkyTone(stops[index + 1]) * share).color
    }
}

extension SkyField {
    /// Only the colours of a weather, for a page that has none to paint: no sun, no cloud, and nothing that falls.
    static func calm(_ backdrop: Backdrop, isDark: Bool) -> [SkyField] {
        (isDark ? darkCalm : lightCalm)[backdrop] ?? fields(backdrop, isDark: isDark)
    }

    private static let lightCalm = calm(isDark: false)
    private static let darkCalm = calm(isDark: true)

    private static func calm(isDark: Bool) -> [Backdrop: [SkyField]] {
        Dictionary(uniqueKeysWithValues: Backdrop.allCases.map { backdrop in
            let isOpen = backdrop == .sun || backdrop == .heat || backdrop == .night
            let tones = SkyTones(
                SkyWeather(backdrop: backdrop, cloud: isOpen ? 0 : 1, sunHeight: backdrop == .night ? -30 : 45),
                isDark: isDark)
            return (backdrop, isOpen ? tones.fields : stripes(tones.stops))
        })
    }

    /// From the top down to the rim.
    static func stripes(_ colors: [LinearColor]) -> [SkyField] {
        colors.enumerated().map { SkyField(y: Double($0) / Double(colors.count - 1), $1) }
    }

    /// A stripe across the whole sky.
    private init(y: Double, _ color: LinearColor) {
        self.init(x: 0.5, y: y, 0, width: 100, height: 0.06)
        self.color = color
    }
}

/// A colour with its thickness, on the screen's own scale and multiplied by that, as layers are laid over each other.
struct SkyTone: Sendable, Hashable {
    var red = 0.0, green = 0.0, blue = 0.0
    var cover = 0.0

    static func + (one: SkyTone, other: SkyTone) -> SkyTone {
        SkyTone(
            red: one.red + other.red, green: one.green + other.green, blue: one.blue + other.blue,
            cover: one.cover + other.cover)
    }

    static func * (tone: SkyTone, share: Double) -> SkyTone {
        SkyTone(red: tone.red * share, green: tone.green * share, blue: tone.blue * share, cover: tone.cover * share)
    }
}

extension SkyTone {
    init(_ hex: UInt32) {
        func part(_ shift: UInt32) -> Double { Double(hex >> shift & 0xff) / 255 }
        self.init(red: part(16), green: part(8), blue: part(0), cover: 1)
    }

    init(_ light: LinearColor) {
        self.init(
            red: LinearColor.screen(light.red), green: LinearColor.screen(light.green),
            blue: LinearColor.screen(light.blue), cover: 1)
    }

    /// As light, of a tone that covers fully.
    var color: LinearColor {
        func light(_ value: Double) -> Double {
            value <= 0.04045 ? max(0, value) / 12.92 : pow((min(1, value) + 0.055) / 1.055, 2.4)
        }
        return LinearColor(red: light(red), green: light(green), blue: light(blue))
    }
}

/// What the pictures of the covers hold in each eighth of their height, on the whole. `Tools/sky/air` prints it when it
/// paints them.
struct AirRows: Sendable {
    /// In thousandths, from the top: sun, open, back and thickness.
    let rows: [[Double]]

    static let all: [String: AirRows] = [
        "SkyAirBroken": AirRows(rows: [
            [216, 378, 220, 957], [205, 372, 185, 866], [210, 422, 188, 900], [170, 462, 172, 860],
            [281, 417, 289, 775], [334, 473, 326, 905], [212, 452, 178, 972], [174, 476, 139, 991],
        ]),
        "SkyAirCeiling": AirRows(rows: [
            [338, 441, 361, 1000], [267, 552, 343, 1000], [279, 473, 325, 1000], [206, 525, 240, 1000],
            [229, 528, 236, 1000], [200, 508, 220, 1000], [213, 454, 170, 1000], [171, 466, 125, 1000],
        ]),
        "SkyAirFog": AirRows(rows: [
            [0, 0, 0, 0], [25, 25, 25, 25], [303, 306, 302, 323], [325, 329, 385, 422],
            [487, 500, 476, 706], [401, 412, 358, 769], [108, 103, 225, 314], [0, 0, 0, 0],
        ]),
        "SkyAirStorm": AirRows(rows: [
            [184, 503, 204, 1000], [217, 523, 269, 1000], [261, 504, 342, 1000], [383, 625, 526, 1000],
            [417, 499, 482, 1000], [321, 458, 333, 1000], [185, 460, 172, 1000], [254, 551, 257, 1000],
        ]),
    ]

    func tone(_ lights: AirLights, down: Double) -> SkyTone {
        // Each stands for the middle of its eighth.
        let place = min(Double(rows.count - 1), max(0, down * Double(rows.count) - 0.5))
        let index = min(rows.count - 2, Int(place)), share = place - Double(index)
        let row = zip(rows[index], rows[index + 1]).map { ($0 * (1 - share) + $1 * share) / 1000 }
        var tone = SkyTone(lights.base) * row[3] + SkyTone(lights.sun) * row[0] + SkyTone(lights.open) * row[1]
            + SkyTone(lights.back) * row[2]
        tone.cover = row[3]
        return tone
    }
}
