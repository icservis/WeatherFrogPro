import SwiftUI
import WeatherFrogKit

/// What the sky of a wide window is composed for, in points from the window's upper left corner.
struct WideSkyRoom: Sendable, Hashable {
    var size: CGSize
    /// Where the land begins.
    var rim: CGFloat
    /// The large number with high and low, as they stand while the page is not moved aside.
    var number: CGRect
    /// The words on the sky at rest, the page's only. The clouds one looks at stand beside them.
    var words: CGRect
    /// The buttons at the page's upper end.
    var tools: CGRect
    var isMirrored = false
    /// Pixels to a point.
    var scale: CGFloat = 2

    /// For what a phone's sky has as well.
    fileprivate var plain: SkyRoom {
        SkyRoom(size: size, rim: rim, number: number, quiet: [words], isMirrored: isMirrored)
    }
}

/// The sky of a wide window: the light, the clouds and what falls of a phone's, composed anew. Nothing in it is
/// larger than there. A wide sky has more clouds and more air between them.
///
/// The clouds follow one another in a train that is longer than any window, so that none is seen twice and there is
/// always one on the way. Their places depend on the page only through what stands in it, point for point, and no
/// picture depends on the size of the window: so it can grow and nothing is painted.
struct WideAir: Sendable {
    private(set) var sky: AirSky
    /// Beside words these are thinner: clouds as little as `calm` says.
    private(set) var calm = 1.0

    private let weather: SkyWeather
    private let room: WideSkyRoom
    private let mood: AirMood
    private let isDark: Bool
    private let push: Double
    /// The length of the train.
    static let lap: CGFloat = 3600

    init(_ weather: SkyWeather, in room: WideSkyRoom, isDark: Bool) {
        self.weather = weather
        self.room = room
        self.isDark = isDark
        mood = AirMood(weather, isDark: isDark)
        // Without wind they go to the right.
        push = 5 + 9 * weather.wind
        sky = AirSky(weather, in: room.plain, isDark: isDark)
        if !sky.stars.isEmpty { stars() }
        if AirFair.isFair(weather, mood) {
            fair()
        } else {
            roof()
            calm = 0.65
        }
        if weather.hasLightning { strike() }
        if weather.fall == .snow || weather.fall == .rain || weather.fall == .hail { spread() }
    }

    /// From the back to the front, each with its calm beside the words, wherever those are now.
    /// - Parameters:
    ///   - small: words, signs and buttons.
    ///   - number: the large one, `.zero` while it is not shown.
    ///   - figures: its minus, its digits and its ring, each by itself. Between them it falls on, or a wide sky would
    ///     have a hole as large as the number.
    ///   - hasMoreContrast: then the clouds beside them are half as strong.
    ///   - gone: where only the colours of the sky are, behind a list down to the foot.
    func veils(
        small: [CGRect], number: CGRect, figures: [CGRect] = [], hasMoreContrast: Bool = false,
        gone: [CGRect]
    ) -> [SkyVeil] {
        let all = small + (number.isEmpty ? [] : [number])
        // Thick snow would end in an edge.
        let falls = figures.isEmpty ? all : small + figures, fade: CGFloat = weather.fall == .snow ? 48 : 18
        func veil(
            _ id: SkyVeil.Level, _ drifts: [SkyDrift], _ quiet: [CGRect], _ calm: Double, _ reach: CGFloat
        ) -> SkyVeil {
            SkyVeil(id: id, drifts: drifts, quiet: quiet, calm: calm, reach: reach, gone: gone)
        }
        return [
            veil(.stars, sky.stars, all, 0.1, 18),
            veil(.clouds, sky.clouds, hasMoreContrast ? all : small, hasMoreContrast ? calm / 2 : calm, 60),
            veil(.silver, sky.silver, all, 0.05, 60),
            // They fall on, also beside the page.
            SkyVeil(id: .sparse, drifts: sky.sparse, quiet: falls, calm: 0.08, reach: fade),
            SkyVeil(id: .bold, drifts: sky.bold, quiet: falls, calm: 0.05, reach: fade),
        ].filter { !$0.drifts.isEmpty }
    }

    // MARK: Free places

    /// Beside the number at its outer side, and between it and the words.
    private var outside: ClosedRange<CGFloat> {
        room.isMirrored
            ? 0...max(1, room.number.minX) : min(room.number.maxX, room.size.width - 1)...room.size.width
    }
    private var between: ClosedRange<CGFloat> {
        let (from, to) = room.isMirrored
            ? (room.number.maxX, room.words.minX) : (room.words.maxX, room.number.minX)
        return min(from, to)...max(from, to)
    }

    // MARK: The sun

    /// Where it belongs by the hour, in what words and number leave free.
    private var sun: CGPoint {
        let low = 1 - min(1, max(0, weather.sunHeight) / 45)
        // Low, it stands on the peak of a cloud.
        let y = room.rim * (0.17 + (weather.cover < .some ? 0.24 : 0.12) * low)
        let isFree = { (gap: ClosedRange<CGFloat>, need: CGFloat) in gap.upperBound - gap.lowerBound >= need }
        // Morning on the left, evening on the right.
        let gaps = [outside, between].sorted { $0.lowerBound < $1.lowerBound }
        let wished = weather.sunSide < -0.35 ? gaps[0] : gaps[1]
        if let gap = [wished, outside, between].first(where: { isFree($0, 130) }) {
            let share = 0.5 + 0.22 * weather.sunSide
            return CGPoint(x: gap.lowerBound + (gap.upperBound - gap.lowerBound) * share, y: y)
        }
        // No room beside them: under the buttons, over high and low.
        let x = room.isMirrored ? 46 : room.size.width - 46
        return CGPoint(x: x, y: max(room.tools.maxY + 44, room.rim * 0.3))
    }

    private func light(_ id: String, _ picture: SkyPicture, _ width: CGFloat) -> SkyDrift {
        SkyDrift(
            id: id, picture: picture,
            frame: CGRect(x: sun.x - width / 2, y: sun.y - width / 2, width: width, height: width), repeats: [])
    }

    // MARK: Clouds

    private enum Form: String {
        case great = "SkyAirCumulus", long = "SkyAirCumulusWide", small = "SkyAirCumulusSmall"

        /// Of the picture, in pixels.
        var size: CGSize {
            switch self {
            case .great: CGSize(width: 1000, height: 720)
            case .long: CGSize(width: 1080, height: 600)
            case .small: CGSize(width: 540, height: 367)
            }
        }
    }

    /// One of the train. `height` and `foot`, over the land, are shares of the sky's height.
    private func cloud(
        _ id: String, _ form: Form, _ lights: AirLights, middle: CGFloat, height: CGFloat, foot: CGFloat,
        speed: Double, sun: CGFloat?
    ) -> SkyDrift {
        // Never larger than it has pixels for.
        let tall = min(height * room.rim, form.size.height / room.scale)
        let wide = tall * form.size.width / form.size.height
        return SkyDrift(
            id: id, picture: .air(form.rawValue, lights),
            frame: CGRect(x: middle - wide / 2, y: room.rim * (1 - foot) - tall, width: wide, height: tall),
            period: CGSize(width: Self.lap, height: 0), speed: CGVector(dx: push * speed, dy: 0),
            // They are painted with the sun on their right.
            isMirrored: sun.map { middle > $0 + 90 } ?? false)
    }

    private mutating func fair() {
        var tones = AirFairTones(mood, low: 1 - min(1, max(0, weather.sunHeight / 30)))
        // They pass behind the white number as well, so their bright edges are in the layer that ends there.
        if tones.silver != nil { tones.middle.back = 0 }
        let isSunSeen = mood != .night && weather.isDaylight
        var clouds: [SkyDrift] = sky.clouds.filter { $0.id == "milky way" }
        if weather.cover > .none {
            for (index, x) in [0.22, 0.72, 1.3].enumerated() {
                clouds.append(SkyDrift(
                    id: "ice \(index)", picture: .air("SkyAirCirrus", tones.ice),
                    frame: CGRect(x: x * 1200, y: -34 + 26 * CGFloat(index % 2), width: 480, height: 192),
                    period: CGSize(width: 2300, height: 0), speed: CGVector(dx: push * 0.12, dy: 0),
                    opacity: tones.iceOpacity))
            }
        }
        if isSunSeen, let sun = tones.sun {
            clouds.append(light("sun", .airSun(sun), weather.cover == .none ? 740 : 660))
        }
        if weather.cover > .none { clouds += heaps(tones, sun: isSunSeen ? sun.x : nil) }
        if isSunSeen, weather.cover > .none, let veil = tones.veil {
            clouds.append(light("veil", .glow(veil.color, veil.strength), 260))
        }
        sky.clouds = clouds
        sky.silver = silver(tones)
        calm = mood == .dim ? 0.36 : 0.7
    }

    private func heaps(_ tones: AirFairTones, sun: CGFloat?) -> [SkyDrift] {
        let rim = room.rim
        var clouds: [SkyDrift] = []
        // Low over the land and far away.
        for (index, place) in [(x: -60.0, width: 420.0), (x: 560, width: 330), (x: 1120, width: 440)].enumerated() {
            clouds.append(SkyDrift(
                id: "far \(index)", picture: .air("SkyAirCumuliFar", tones.far),
                frame: CGRect(x: place.x, y: rim - place.width * 0.155, width: place.width, height: place.width / 5),
                period: CGSize(width: 1790, height: 0), speed: CGVector(dx: push * 0.05, dy: 0), opacity: 0.9))
        }
        // The two one looks at: at the outer side of the number, and before it, a little behind its first figure.
        let side: CGFloat = room.isMirrored ? -1 : 1
        let outer = room.isMirrored
            ? max(room.number.minX - rim * 0.36, rim * 0.05)
            : min(room.number.maxX + rim * 0.36, room.size.width - rim * 0.05)
        let inner = (room.isMirrored ? room.number.maxX : room.number.minX) - side * rim * 0.42
        guard weather.cover > .few else {
            // A few small ones.
            let places: [(id: String, x: CGFloat, height: CGFloat, foot: CGFloat)] = [
                ("small 0", outer + side * 10, 0.3, 0.2), ("small 1", inner - side * 40, 0.36, 0.14),
                ("small 2", inner - side * 520, 0.26, 0.24), ("small 3", outer + side * 480, 0.34, 0.16),
                ("small 4", outer + side * 1010, 0.28, 0.22), ("small 5", inner - side * 1080, 0.3, 0.18),
            ]
            return clouds + places.map {
                cloud(
                    $0.id, .small, tones.near, middle: $0.x, height: $0.height, foot: $0.foot, speed: 0.2, sun: sun)
            }
        }
        // Behind them, smaller and slower.
        let middle: [(id: String, x: CGFloat, height: CGFloat, foot: CGFloat)] = [
            ("small 0", inner + side * 150, 0.32, 0.3), ("small 1", inner - side * 330, 0.3, 0.17),
            ("small 2", outer + side * 330, 0.34, 0.2), ("small 3", outer + side * 860, 0.3, 0.28),
            ("small 4", inner - side * 900, 0.34, 0.24), ("small 5", outer + side * 1400, 0.3, 0.18),
        ]
        clouds += middle.map {
            cloud($0.id, .small, tones.middle, middle: $0.x, height: $0.height, foot: $0.foot, speed: 0.12, sun: sun)
        }
        let near: [(id: String, form: Form, x: CGFloat, height: CGFloat, foot: CGFloat)] = [
            ("second", .long, inner - side * 620, 0.5, 0.2), ("great", .great, inner, 0.6, 0.12),
            ("third", .long, outer, 0.46, 0.18), ("fourth", .great, outer + side * 560, 0.6, 0.12),
            ("fifth", .long, outer + side * 1080, 0.54, 0.15), ("sixth", .great, inner - side * 1180, 0.54, 0.14),
        ]
        return clouds + near.map {
            cloud($0.id, $0.form, tones.near, middle: $0.x, height: $0.height, foot: $0.foot, speed: 0.3, sun: sun)
        }
    }

    /// The burning edges once more, for white words only where none are.
    private func silver(_ tones: AirFairTones) -> [SkyDrift] {
        guard let light = tones.silver else { return [] }
        let forms: [String: Form] = [
            "second": .long, "great": .great, "third": .long, "fourth": .great, "fifth": .long, "sixth": .great,
        ]
        return sky.clouds.compactMap { cloud in
            let isSmall = cloud.id.hasPrefix("small")
            guard let form = isSmall ? .small : forms[cloud.id] else { return nil }
            var edge = cloud
            edge.picture = .airSilver(form.rawValue, light)
            if isSmall { edge.opacity *= 0.55 }
            return edge
        }
    }

    /// The cover at one size, whatever the height of the sky, with its horizon on the land. A high sky needs one with
    /// more pixels.
    private mutating func roof() {
        let foot = room.rim + 60, isLarge = foot > 512
        let height: CGFloat = isLarge ? 640 : 512, lap = 12.0 / (isLarge ? 2560 : 2048)
        // Where even that ends, it begins at the top and ends behind the sheet's upper edge.
        let deck = CGRect(x: -90, y: min(0, foot - height), width: height * 2, height: height)
        let cover = AirRoof(weather, mood, isDark: isDark), large = isLarge ? "Large" : ""
        // An open iPhone has little memory, and its windows few sizes: it goes without what lies above the screen.
        let above = room.scale > 2 ? (-deck.minY / 64).rounded(.down) * 64 : 0
        sky.clouds = sky.clouds.map { cloud in
            guard cloud.id == "roof" || cloud.id == "flash" else { return cloud }
            var drift = cloud
            drift.picture = cloud.id == "flash"
                ? .air(AirRoof.Kind.heavy.rawValue + large, AirSky.flashLights, lap: lap, without: above / height)
                : .air(cover.kind.rawValue + large, cover.lights, lap: lap, without: above / height)
            drift.period = deck.size
            drift.frame = deck
            drift.frame.size.width *= 1 + lap
            drift.frame.origin.y += above
            drift.frame.size.height -= above
            return drift
        }
    }

    // MARK: Night

    private mutating func stars() {
        let light = 1 - weather.cloud
        sky.clouds = sky.clouds.map { cloud in
            guard cloud.id == "milky way" else { return cloud }
            return milkyWay("milky way", WideStars.band, light)
        }
        sky.stars = [
            milkyWay("dust", WideStars.dust, light),
            SkyDrift(
                id: "stars", picture: WideStars.field, frame: CGRect(origin: .zero, size: WideStars.size),
                opacity: light),
        ]
        sky.stars += WideStars.twinkling.enumerated().map { index, star in
            SkyDrift(
                id: "twinkle \(index)", picture: WideStars.star,
                frame: CGRect(x: star.place.x - 6, y: star.place.y - 6, width: 12, height: 12), repeats: [],
                opacity: light, pulse: star.pulse)
        }
    }

    /// Once across the sky, from the land up over the number.
    private func milkyWay(_ id: String, _ picture: SkyPicture, _ light: Double) -> SkyDrift {
        SkyDrift(
            id: id, picture: picture,
            frame: CGRect(
                x: room.number.midX - WideStars.way.width * (room.isMirrored ? 0.38 : 0.62),
                y: (room.rim - WideStars.way.height) / 2, width: WideStars.way.width, height: WideStars.way.height),
            repeats: [], opacity: light, isMirrored: room.isMirrored)
    }

    // MARK: Lightning and what falls

    /// It strikes in the larger of the free places, down to the land. Without one it is farther away, and so smaller,
    /// under the words.
    private mutating func strike() {
        let gap = [outside, between].max { $0.upperBound - $0.lowerBound < $1.upperBound - $1.lowerBound } ?? outside
        let isFree = gap.upperBound - gap.lowerBound > 110
        let foot = room.rim + 14, most = isFree ? room.rim * 0.86 : max(90, foot - room.words.maxY - 10)
        // Its picture has 840 pixels.
        let height = min(most, 280), width = height * 130 / 280
        let middle = isFree ? (gap.lowerBound + gap.upperBound) / 2 : room.words.midX
        let bolt = CGRect(x: middle - width / 2, y: foot - height, width: width, height: height)
        // Where a phone's words stood in its way, it fades among the drops. Here it has a place of its own.
        sky.clouds += sky.bold.filter { $0.id == "bolt" }
        sky.bold.removeAll { $0.id == "bolt" }
        sky.clouds = sky.clouds.map { cloud in
            var drift = cloud
            if cloud.id == "bolt" { (drift.frame, drift.isMirrored) = (bolt, room.isMirrored) }
            if cloud.id == "bolt light" { drift.frame = bolt.insetBy(dx: -width, dy: -height * 0.25) }
            return drift
        }
    }

    /// A few large drops and flakes in a tile would be seen to come again across a wide window. So each such layer is
    /// joined by the same one at another pace and a little smaller, which never meet twice in the same way.
    private mutating func spread() {
        sky.bold = sky.bold.flatMap { drift -> [SkyDrift] in
            guard drift.frame.width > 350 else { return [drift] }
            var other = drift
            other.id += " too"
            let share = 0.81
            other.frame = CGRect(
                x: 170, y: 90, width: drift.frame.width * share, height: drift.frame.height * share)
            other.isMirrored = weather.fall == .snow
            other.speed = CGVector(dx: drift.speed.dx * share, dy: drift.speed.dy * share)
            return [drift, other]
        }
    }
}

/// The stars of a wide night. One field is wider than most windows, so that no figure of stars is seen twice.
enum WideStars {
    static let size = CGSize(width: 1380, height: 460)
    static let way = CGSize(width: 1100, height: 640)

    /// Many faint ones for each bright one, and all of them sink into the air above the land.
    static let field = SkyPicture.tile("wide stars", size: size, reach: 4) { context in
        var dice = Dice(5)
        for _ in 0..<1350 {
            let place = CGPoint(x: dice.next() * size.width, y: pow(dice.next(), 1.25) * size.height)
            draw(at: place, bright: pow(dice.next(), 5), warm: dice.next(), in: context)
        }
    }

    static let star = SkyPicture.tile("wide star", size: CGSize(width: 12, height: 12), reach: 0) { context in
        draw(at: CGPoint(x: 6, y: 6), bright: 0.9, warm: 0.4, in: context)
    }

    private static func draw(at place: CGPoint, bright: Double, warm: Double, in context: CGContext) {
        let air = max(0, 1 - pow(place.y / size.height, 2.2) * 1.3)
        let radius = 0.35 + 0.85 * bright, light = (0.22 + 0.78 * bright) * air
        func disc(_ radius: Double, _ light: Double) {
            context.setFillColor(CGColor(srgbRed: 1 - 0.16 * warm, green: 0.94, blue: 0.84 + 0.16 * warm, alpha: light))
            context.fillEllipse(
                in: CGRect(x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius))
        }
        if bright > 0.6 { disc(radius * 3, light * 0.07); disc(radius * 1.9, light * 0.16) }
        disc(radius, light)
    }

    /// Those that twinkle, each in its own time, over the widest window.
    static let twinkling: [(place: CGPoint, pulse: SkyPulse)] = {
        var dice = Dice(71)
        return (0..<22).map { index in
            let period = 4.7 + 5 * dice.next()
            let beats = [(0.0, 1.0), (0.3, 0.55), (0.45, 0.95), (0.7, 0.35)]
            return (
                CGPoint(x: (Double(index) + dice.next()) * 118, y: 12 + 230 * dice.next()),
                SkyPulse(
                    beats: beats.map { .init(time: $0.0 * period, light: $0.1) }, period: period, still: 0.9)
            )
        }
    }()

    /// Somewhere in the band, which rises from the lower left to the upper right in a flat bend.
    private static func place(_ wide: Double, _ dice: inout Dice) -> CGPoint {
        let along = dice.next()
        // Three throws together lie thick in the middle.
        let off = (dice.next() + dice.next() + dice.next() - 1.5) * wide
        let x = 90 + along * (way.width - 180), y = way.height - 70 - (way.height - 140) * pow(along, 0.8)
        return CGPoint(x: x + off * 0.45, y: y + off * 0.9)
    }

    /// The glow of all the stars too faint to be told apart. So soft that few pixels are enough.
    static let band = SkyPicture.tile("wide milky way", size: way, scale: 0.75, reach: 0) { context in
        var dice = Dice(29)
        for _ in 0..<420 {
            let at = place(88, &dice), radius = 18 + 44 * dice.next()
            // It ends nowhere at once.
            let end = min(1, min(at.x, way.width - at.x) / 260)
            guard at.x > radius, at.x < way.width - radius, at.y > radius, at.y < way.height - radius,
                  let glow = CGGradient(
                    colorsSpace: nil, colors: [
                        CGColor(srgbRed: 0.62, green: 0.66, blue: 0.95, alpha: 0.034 * end),
                        CGColor(srgbRed: 0.62, green: 0.66, blue: 0.95, alpha: 0),
                    ] as CFArray, locations: nil) else { continue }
            context.drawRadialGradient(
                glow, startCenter: at, startRadius: 0, endCenter: at, endRadius: radius, options: [])
        }
    }

    /// The faintest that are still points. Beside words they thin out as the other stars do.
    static let dust = SkyPicture.tile("wide star dust", size: way, reach: 0) { context in
        var dice = Dice(31)
        for _ in 0..<3600 {
            let at = place(130, &dice), radius = 0.22 + 0.3 * dice.next()
            let end = max(0, min(1, min(at.x, way.width - at.x) / 200))
            context.setFillColor(CGColor(
                srgbRed: 0.88, green: 0.9, blue: 1, alpha: (0.1 + 0.35 * pow(dice.next(), 3)) * end))
            context.fillEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: 2 * radius, height: 2 * radius))
        }
    }
}
