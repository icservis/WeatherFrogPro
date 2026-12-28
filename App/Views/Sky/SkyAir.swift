import SwiftUI
import WeatherFrogKit

/// The sky of a phone's page: the real sky through a window.
struct SkyAir: View {
    let slot: SkySlot
    let scene: SkyScene

    var body: some View {
        content
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        switch slot {
        case .behind:
            let sky = AirSky(scene)
            StageSky(fields: sky.fields, stage: scene.stage)
                .recolors()
            SkyAirLayers(sky: sky, room: scene.room, isCovered: scene.isCovered, isCalm: scene.isCalm)
                .coversSky(scene.stage, composedFor: scene.room.size)
        case .front:
            // No drops on the digits for those who asked for more contrast.
            if !scene.isCalm {
                AirNumberWeather(scene: scene)
                    // What lies on a number goes with it, see `TodayNumber`.
                    .fadesOver(scene.number.signs)
                    .follows(isNested: true) { [motion = scene.motion] in motion.big($0) }
            }
            let sky = AirSky(scene)
            ZStack(alignment: .topLeading) {
                if !sky.before.isEmpty {
                    SkyLayers(
                        drifts: sky.before, isCovered: scene.isCovered,
                        quiet: scene.isCalm ? [scene.room.number] : [], calm: scene.isCalm ? 0.2 : 1, reach: 40)
                        .coversSky(scene.stage, composedFor: scene.room.size)
                }
            }
            .recolors()
        case .rim:
            ZStack(alignment: .topLeading) {
                if scene.weather.fall == .snow {
                    LyingSnow()
                        .frame(width: scene.stage.size.width)
                        .offset(y: -LyingSnow.edge)
                } else if scene.weather.fall == .rain || scene.weather.fall == .hail {
                    AirSplashes(scene: scene)
                }
            }
            .recolors()
            // Both lie on the rim and go with it, also while they fade.
            .follows { [motion = scene.motion] in Pose(y: motion.rim($0)) }
        }
    }
}

/// Everything that drifts behind words and number, over the colours of the sky. It fills the frame it gets, which is
/// that of the room, and is held there by whoever scrolls.
struct SkyAirLayers: View {
    let sky: AirSky
    let room: SkyRoom
    var isCovered = false
    var isCalm = false

    var body: some View {
        ZStack {
            ForEach(sky.veils(in: room, isCalm: isCalm)) { veil in
                SkyLayers(
                    drifts: veil.drifts, isCovered: isCovered, quiet: veil.quiet, calm: veil.calm, reach: veil.reach)
                    .lies(at: veil.id)
            }
        }
        // What fell and does no longer fades as well.
        .recolors()
    }
}

/// Drifts that fade together beside words.
struct SkyVeil: Sendable, Identifiable {
    /// From the back to the front.
    enum Level: Int, Sendable {
        case stars, clouds, silver, fall, sparse, bold, before
    }

    var id: Level
    var drifts: [SkyDrift]
    var quiet: [CGRect]
    var calm: Double
    var reach: CGFloat = 18
    /// Where nothing of them is left.
    var gone: [CGRect] = []
}

extension View {
    /// What goes keeps its place between the others. Otherwise rain that ends would slip behind the clouds.
    func lies(at level: SkyVeil.Level) -> some View { zIndex(Double(level.rawValue)) }
}

extension AirSky {
    /// All that lies behind words and number, from the back to the front.
    ///
    /// They thin out beside words and the number, the bright ones more, so little that it does not show as a hole.
    /// - Parameter isCalm: hardly anything moves behind words, for those who asked for more contrast.
    func veils(in room: SkyRoom, isCalm: Bool = false) -> [SkyVeil] {
        let number = room.number
        // From the number on to the edge of the sky, or a lit scrap would be left between them.
        let beyond = room.isMirrored
            ? CGRect(x: number.minX, y: number.minY, width: room.size.width - number.minX, height: number.height)
            : CGRect(x: 0, y: number.minY, width: number.maxX, height: number.height)
        let words = room.quiet + (number.isEmpty ? [] : [number])
        if isCalm {
            return [
                SkyVeil(id: .stars, drifts: stars, quiet: words, calm: 0, reach: 40),
                SkyVeil(id: .clouds, drifts: clouds, quiet: words, calm: 0.4, reach: 70),
                SkyVeil(id: .fall, drifts: sparse + bold, quiet: words, calm: 0, reach: 40),
            ].filter { !$0.drifts.isEmpty }
        }
        return [
            SkyVeil(id: .stars, drifts: stars, quiet: words, calm: 0.1),
            SkyVeil(id: .clouds, drifts: clouds, quiet: thin, calm: AirFair.calm, reach: 60),
            SkyVeil(
                id: .silver, drifts: silver, quiet: room.quiet + (number.isEmpty ? [] : [beyond]), calm: 0.05,
                reach: 60),
            SkyVeil(id: .sparse, drifts: sparse, quiet: words, calm: 0.18),
            SkyVeil(id: .bold, drifts: bold, quiet: words, calm: 0.1),
        ].filter { !$0.drifts.isEmpty }
    }
}

/// What stands and drifts in the sky of a weather, each from the back to the front.
struct AirSky: Sendable {
    var fields: [SkyField]
    /// Behind the clouds.
    var stars: [SkyDrift] = []
    var clouds: [SkyDrift] = []
    /// The burning edges of clouds, where no words are.
    var silver: [SkyDrift] = []
    /// Where the clouds are a little thinner, because small figures stand there.
    var thin: [CGRect] = []
    /// Drops, flakes, first the fine ones.
    var sparse: [SkyDrift] = [], bold: [SkyDrift] = []
    /// Over the number.
    var before: [SkyDrift] = []

    private let weather: SkyWeather
    private let mood: AirMood
    private let tones: AirTones
    private let isDark: Bool
    private let size: CGSize
    private let quiet: [CGRect]
    private let rim: CGFloat
    /// Points a second of what drifts overhead. What is far away goes slower.
    private let push: Double

    init(_ scene: SkyScene) { self.init(scene.weather, in: scene.room, isDark: scene.isDark) }

    init(_ weather: SkyWeather, in room: SkyRoom, isDark: Bool) {
        guard room.isMirrored else {
            self.init(composing: weather, in: room, isDark: isDark)
            return
        }
        // Composed as if it were not, with the world turned round, and turned back as a whole: so sun and wind stay
        // where they are, and what stands beside the words stands on their other side.
        var turned = weather
        turned.wind = -weather.wind
        turned.sunSide = -weather.sunSide
        self.init(composing: turned, in: room.mirrored, isDark: isDark, drift: -1)
        func mirror(_ drifts: [SkyDrift]) -> [SkyDrift] { drifts.map { $0.mirrored(in: room.size.width) } }
        fields = fields.map(\.mirrored)
        (stars, clouds, silver) = (mirror(stars), mirror(clouds), mirror(silver))
        (sparse, bold, before) = (mirror(sparse), mirror(bold), mirror(before))
        thin = thin.map { $0.mirrored(in: room.size.width) }
    }

    /// - Parameter drift: 1, or -1 when the clouds go to the left without wind.
    private init(composing weather: SkyWeather, in room: SkyRoom, isDark: Bool, drift: Double = 1) {
        self.weather = weather
        mood = AirMood(weather, isDark: isDark)
        tones = AirTones(
            mood, isOpen: weather.cover < .closed && !weather.isFogged, isDark: isDark)
        self.isDark = isDark
        size = room.size
        quiet = room.quiet
        rim = room.rim
        push = 5 * drift + 9 * weather.wind
        let usual = SkyField.fields(weather.backdrop, isDark: isDark)
        fields = tones.fields ?? usual
        lightUp()
        if AirFair.isFair(weather, mood) {
            let fair = AirFair(weather, mood, in: room, push: push)
            fields = fair.fields ?? usual
            clouds += fair.clouds
            silver = fair.silver
            thin = fair.figures
        } else {
            cover()
        }
        if weather.hasLightning { flash() }
        if weather.fog > 0 { fog() }
        fall()
        if room.goesOnBelow {
            // Under the glow of a town the land is dark.
            sink(into: SkyTones(weather, isDark: isDark).light(down: mood == .night ? 0.6 : 1))
        }
    }

    // MARK: Light

    private mutating func lightUp() {
        guard mood == .night, weather.cover <= .some, !weather.isFogged else { return }
        // Without the words' calm, whose border would show in its glow.
        clouds.append(SkyDrift(
            id: "milky way", picture: AirStars.band, frame: CGRect(origin: .zero, size: AirStars.size),
            opacity: 1 - weather.cloud))
        for (index, field) in AirStars.all.enumerated() {
            stars.append(SkyDrift(
                id: "stars \(index)", picture: field.picture, frame: CGRect(origin: .zero, size: AirStars.size),
                opacity: 1 - weather.cloud, pulse: field.pulse))
        }
    }

    // MARK: Clouds

    private func cloud(
        _ id: String, _ asset: String, _ lights: AirLights, _ frame: CGRect, speed: Double, opacity: Double = 1
    ) -> SkyDrift {
        SkyDrift(
            id: id, picture: .air(asset, lights), frame: frame,
            speed: CGVector(dx: push * speed, dy: 0), opacity: opacity, isMirrored: weather.sunSide > 0)
    }

    /// One without an end from left to right, whose picture is so many pixels wide.
    private func endless(
        _ id: String, _ asset: String, _ lights: AirLights, _ frame: CGRect, pixels: Double, speed: Double,
        opacity: Double = 1
    ) -> SkyDrift {
        let lap = 12 / pixels
        var drift = cloud(id, asset, lights, frame, speed: speed, opacity: opacity)
        drift.picture = .air(asset, lights, lap: lap)
        drift.period = frame.size
        drift.frame.size.width *= 1 + lap
        return drift
    }

    private mutating func cover() {
        guard weather.cover > .some, !weather.isFogged else { return }
        let deck = CGRect(x: -90, y: 0, width: (rim + 60) * 2, height: rim + 60)
        let roof = AirRoof(weather, mood, isDark: isDark)
        fields = roof.fields ?? fields
        clouds.append(endless("roof", roof.kind.rawValue, roof.lights, deck, pixels: 2048, speed: 0.7))
        if let mist = roof.mist {
            clouds.append(endless(
                    "mist far", "SkyAirFog", mist, CGRect(x: -260, y: rim * 0.12, width: 1100, height: 330),
                    pixels: 1600, speed: 0.9,
                opacity: 0.45))
            clouds.append(endless(
                    "mist near", "SkyAirFog", mist, CGRect(x: -620, y: rim * 0.5, width: 1300, height: 300),
                    pixels: 1600, speed: 1.5,
                opacity: 0.6))
        }
        // In the distance everything sinks into the air.
        clouds.append(SkyDrift(
            id: "haze", picture: .haze(roof.haze.color, roof.haze.strength),
            frame: CGRect(x: 0, y: rim * 0.4, width: size.width, height: rim * 0.6 + 60), repeats: []))
        // Nothing is seen through a closed one. Where it is thinner, beside words, is more of its own colour.
        if roof.kind != .broken { fields = SkyField.stripes(SkyTones.stops(fields, under: clouds, rim: rim)) }
    }

    /// Beside a sheet no cloud ends: all of them sink into the air over the land, which goes on down to the foot.
    private mutating func sink(into air: LinearColor) {
        let come: CGFloat = 130, top = rim + 40 - come
        clouds.append(SkyDrift(
            id: "land", picture: .land(air, from: come / (size.height - top)),
            frame: CGRect(x: 0, y: top, width: size.width, height: size.height - top), repeats: []))
    }

    static let flashLights = AirLights(0x02030a, sun: 0x2a3247, open: 0x0e121b, back: 0x2e374e)

    /// Light inside the cloud: the same picture once more, only what shines through it.
    private mutating func flash() {
        let deck = CGRect(x: -90, y: 0, width: (rim + 60) * 2, height: rim + 60)
        func pulse(_ start: Double, _ light: Double, still: Double) -> SkyPulse {
            SkyPulse(
                beats: [
                    .init(time: start, light: 0), .init(time: start + 0.05, light: light),
                    .init(time: start + 0.16, light: light * 0.25), .init(time: start + 0.24, light: light * 0.9),
                    .init(time: start + 0.7, light: 0),
                ],
                period: 9, still: still)
        }
        var inside = endless(
            "flash", AirRoof.Kind.heavy.rawValue, Self.flashLights,
            deck,
            pixels: 2048, speed: 0.7)
        inside.pulse = pulse(2.2, 0.75, still: 0.3)
        clouds.append(inside)
        let (bolt, isTight) = Self.bolt(in: size, rim: rim, quiet: quiet)
        clouds.append(SkyDrift(
            id: "bolt light", picture: .glow(0x8fa4e8, 0.5),
                frame: bolt.insetBy(dx: -bolt.width, dy: -bolt.height * 0.25), repeats: [],
                pulse: pulse(6.1, 1, still: 0.75)))
        let strike = SkyDrift(
            id: "bolt", picture: .bolt(seed: 11), frame: bolt, repeats: [], isMirrored: isTight,
            pulse: pulse(6.1, 1, still: 1))
        // Among the bright drops it fades beside words, as they do.
        if isTight { bold.append(strike) } else { clouds.append(strike) }
    }

    private mutating func fog() {
        // Nor does the light of a town come through a thick one.
        if weather.isFogged, !weather.isDaylight {
            let air = LinearColor(hex: tones.fog.base).dimmed(0.7)
            for index in fields.indices where fields[index].y > 1 { fields[index].color = air }
        }
        // At night it is darker.
        let lights = !weather.isDaylight ? tones.fog.dimmed(0.9) : tones.fog
        func bank(
            _ id: String, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ x: CGFloat, _ speed: Double,
            _ opacity: Double
        ) -> SkyDrift {
            endless(
                id, "SkyAirFog", lights, CGRect(x: x, y: y, width: width, height: height), pixels: 1600,
                speed: speed,
                opacity: opacity * min(1, 0.35 + weather.fog))
        }
        clouds.append(bank("fog far", -110, 1500, 460, -260, 0.4, 0.5))
        clouds.append(bank("fog middle", rim * 0.1, 1500, 420, -720, -0.3, 0.7))
        // Towards the land it closes.
        clouds.append(SkyDrift(
            id: "fog haze", picture: .haze(lights.base, 0.85),
            frame: CGRect(x: 0, y: rim * 0.2, width: size.width, height: rim * 0.8 + 60), repeats: []))
        clouds.append(bank("fog near", rim * 0.52, 1300, 340, -200, 0.8, 0.8))
        clouds.append(SkyDrift(
            id: "fog light", picture: .glow(tones.haze.color, 0.45 * tones.haze.strength / 0.4),
            frame: CGRect(x: size.width * 0.35, y: -140, width: 480, height: 420), repeats: []))
        before.append(bank("fog before", rim - 80, 900, 160, -330, 1.3, 0.7))
    }

    // MARK: What falls

    private mutating func fall() {
        let strength = weather.strength, wind = weather.wind
        switch weather.fall {
        case .none:
            return
        case .snow:
            let flakes = AirSnow.drifts(strength: strength, wind: wind)
            (sparse, bold) = (Array(flakes.prefix(1)), Array(flakes.dropFirst()))
        case .sleet:
            let drops = AirRain.drifts(strength: strength * 0.6, wind: wind, depths: 2)
            sparse = Array(drops.prefix(1))
            bold = Array(drops.dropFirst()) + AirSnow.wet(strength: strength, wind: wind)
        case .hail:
            sparse = AirRain.drifts(strength: strength * 0.6, wind: wind, depths: 1)
            bold += AirHail.drifts(strength: strength, wind: wind)
        case .rain:
            let drops = AirRain.drifts(strength: strength, wind: wind)
            sparse = Array(drops.prefix(1))
            bold += drops.dropFirst()
        }
        guard weather.fall != .snow, strength > 0.25 else { return }
        // Where it falls thick, grey curtains hang from the cloud.
        clouds.append(SkyDrift(
            id: "curtain", picture: .curtain(tones.haze.color, 0.1 + 0.45 * strength, slant: AirRain.slant(wind)),
            frame: CGRect(x: 0, y: rim * 0.2, width: 620, height: rim * 0.8 + 60),
            speed: CGVector(dx: push * 1.6, dy: 0)))
    }
}
