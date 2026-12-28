import SwiftUI
import WeatherFrogKit

/// In which light a sky stands. The words are dark only by `day` and in `heat`.
enum AirMood: Sendable, Hashable {
    /// A fair or a grey day, in light mode and in dark mode.
    case day, dim
    /// The sun without a cloud and very warm.
    case heat, dimHeat
    case night
    case wet, storm
    case frost

    init(_ weather: SkyWeather, isDark: Bool) {
        // The palette of heat alone keeps dark words in dark mode.
        let isWhite = switch weather.backdrop {
        case .rain, .night, .frost: true
        case .sun, .cloud: isDark
        case .heat: false
        }
        if weather.hasLightning {
            self = .storm
        } else if weather.fall == .snow || weather.fall == .sleet {
            self = .frost
        } else if weather.fall != .none || weather.backdrop == .rain {
            // Too little falls to be seen, but the words are those of a wet day.
            self = .wet
        } else if isWhite {
            // In fog neither moon nor town is seen.
            self = weather.sunHeight < 0 && weather.fog < 0.45 ? .night : .dim
        } else if weather.backdrop == .heat {
            self = isDark ? .dimHeat : .heat
        } else {
            self = .day
        }
    }
}

/// The colours of a sky.
struct AirTones: Sendable {
    struct Light: Sendable, Hashable {
        var color: UInt32
        var strength: Double
    }

    /// Behind the clouds, `nil` for the colours of the page.
    var fields: [SkyField]?
    var haze: Light
    var fog = AirLights(0xced5da, sun: 0x1c1a17, open: 0x0e0e0e, back: 0x040404)

    /// Deep above, pale and a little warm over the land.
    private static let clearDay = [
        SkyField(x: 0, y: 0, 0x74b6f0, width: 0.42, height: 0.36),
        SkyField(x: 1, y: 0, 0x4a9ce8, width: 0.42, height: 0.36),
        SkyField(x: 0.5, y: 0.45, 0x9acdf5, width: 0.5, height: 0.26),
        SkyField(x: 1.05, y: 0.5, 0x86c2f2, width: 0.4, height: 0.26),
        SkyField(x: -0.05, y: 0.82, 0xe4ecec, width: 0.4, height: 0.24),
        SkyField(x: 0.4, y: 1.06, 0xfff0d6, width: 0.5, height: 0.22),
        SkyField(x: 1, y: 1, 0xd4e9f4, width: 0.4, height: 0.26),
    ]

    /// - Parameters:
    ///   - isOpen: the blue of the sky is seen.
    ///   - isDark: the page is in dark mode.
    init(_ mood: AirMood, isOpen: Bool, isDark: Bool) {
        switch mood {
        case .day, .heat, .dimHeat:
            haze = Light(color: 0xf6f4f0, strength: 0.4)
            if mood == .day { fields = isOpen ? Self.clearDay : nil }
        case .dim:
            haze = Light(color: 0x5c6770, strength: 0.3)
        case .night:
            haze = Light(color: 0xa8602f, strength: 0.4)
        case .wet:
            haze = Light(color: 0x6f8581, strength: 0.4)
        case .storm:
            haze = Light(color: 0x5a7078, strength: 0.4)
        case .frost:
            haze = Light(color: 0x94768c, strength: 0.4)
        }
        if mood == .night || mood == .dim {
            fog = mood == .dim
                ? AirLights(0x44505a, sun: 0x20201e, open: 0x101214, back: 0x040404)
                : AirLights(0x202640, sun: 0x201e22, open: 0x141218, back: 0x040404)
        }
        if isDark, mood == .wet || mood == .storm || mood == .frost {
            haze.strength *= 0.6
        }
    }
}
