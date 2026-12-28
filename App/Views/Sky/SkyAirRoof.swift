import SwiftUI
import WeatherFrogKit

/// The colours of a closed or broken cover, and of the air under it.
struct AirRoof: Sendable, Hashable {
    enum Kind: String, Sendable, Hashable {
        /// Dark clouds with the sky between them, a cover through which it shines, and one that is closed.
        case broken = "SkyAirBroken", cloudy = "SkyAirCeiling", heavy = "SkyAirStorm"
    }

    var kind: Kind
    /// `base` are the bellies, `sun` the edges, `open` the undersides towards the land and `back` where it is thin.
    var lights: AirLights
    /// The air far away, thickest over the land.
    var haze: AirTones.Light
    /// What hangs under it where it drizzles or snows, and hides the land.
    var mist: AirLights?
    /// Behind it, where the colours of the page would look like more cloud.
    var fields: [SkyField]?

    init(_ weather: SkyWeather, _ mood: AirMood, isDark: Bool) {
        let isDrizzle = weather.fall == .rain && weather.strength <= 0.25
        kind = weather.cover < .closed && weather.fall == .none ? .broken
            : weather.fall == .none || isDrizzle ? .cloudy : .heavy
        switch mood {
        case .day, .heat, .dimHeat:
            lights = AirLights(0x93a3b6, sun: 0x3c3830, open: 0x1e1c18, back: 0x282420)
            haze = AirTones.Light(color: 0xf4f3f0, strength: 0.5)
        case .dim where kind == .broken:
            // The blue of a fair day in dark mode, deep enough for white words.
            lights = AirLights(0x1a2430, sun: 0x26292c, open: 0x0c0f12, back: 0x181e22)
            haze = AirTones.Light(color: 0x426180, strength: 0.32)
            fields = [
                SkyField(x: 0, y: 0, 0x1b4a7c, width: 0.42, height: 0.36),
                SkyField(x: 1, y: 0, 0x143c6c, width: 0.42, height: 0.36),
                SkyField(x: 0.5, y: 0.45, 0x215482, width: 0.5, height: 0.26),
                SkyField(x: 1.05, y: 0.5, 0x235786, width: 0.4, height: 0.26),
                SkyField(x: 0, y: 0.85, 0x31648c, width: 0.4, height: 0.24),
                SkyField(x: 0.5, y: 1.08, 0x47708c, width: 0.6, height: 0.16),
            ]
        case .dim:
            lights = AirLights(0x18212b, sun: 0x242628, open: 0x0e1114, back: 0x1c2226)
            haze = AirTones.Light(color: 0x5c6770, strength: 0.4)
        case .night:
            lights = AirLights(0x0a0f20, sun: 0x1a2238, open: 0x1c1312, back: 0x1c2642)
            haze = AirTones.Light(color: 0xa8602f, strength: 0.42)
        case .wet where isDrizzle:
            // Milky: the light is spread by the fine drops.
            lights = AirLights(0x273a3c, sun: 0x131817, open: 0x0c1110, back: 0x10181a)
            haze = AirTones.Light(color: 0x71868a, strength: 0.55)
            mist = AirLights(0x4c6160, sun: 0x0e1210, open: 0x060808, back: 0x040404)
        case .wet:
            // The heavier it rains, the darker.
            let dark = min(1, max(0, (weather.strength - 0.3) / 0.45))
            lights = AirLights(0x1a2629, sun: 0x2a3132, open: 0x0a0e0e, back: 0x0a1010).dimmed(1 - 0.25 * dark)
            haze = AirTones.Light(color: 0x6a807d, strength: 0.55)
        case .storm:
            lights = AirLights(0x0b121b, sun: 0x28303c, open: 0x0a0e14, back: 0x0c121c)
            haze = AirTones.Light(color: 0x506674, strength: 0.52)
        case .frost:
            // The thicker it falls, the less is seen of the land.
            let thick = weather.fall == .snow ? AirSnow.pour(weather.strength) : 0
            lights = AirLights(0x232f47, sun: 0x262b33, open: 0x0c1016, back: 0x0e121a)
            haze = AirTones.Light(color: 0x867794, strength: 0.56 + 0.3 * thick)
            mist = AirLights(0x4a5677, sun: 0x121114, open: 0x0c0c10, back: 0x040404)
        }
        if isDark, mood == .wet || mood == .storm || mood == .frost {
            lights = lights.dimmed(0.78)
            mist = mist?.dimmed(0.78)
            haze.strength *= 0.6
        }
    }
}

extension AirSky {
    /// Where the lightning strikes: beside the number, from the cloud down to the land.
    ///
    /// Where words stand in its way it is narrower and mirrored, so that it bends away from high and low, and goes
    /// down as near to the edge as it can. `isTight` says so: there it has to fade beside them.
    static func bolt(in size: CGSize, rim: CGFloat, quiet: [CGRect]) -> (frame: CGRect, isTight: Bool) {
        let near = CGRect(x: size.width - 108, y: rim * 0.22, width: 130, height: rim * 0.78 + 14)
        // The words need the air around them, and its stem stands between 0.4 and 0.65 of the width.
        let stem = CGRect(x: near.minX + 46, y: near.minY, width: 44, height: near.height)
        guard quiet.contains(where: { $0.intersects(stem) }) else { return (near, false) }
        let width = near.width * 0.7
        return (CGRect(x: size.width - width * 0.77, y: near.minY, width: width, height: near.height), true)
    }
}
