import SwiftUI
import WeatherFrogKit
import WidgetKit

/// The colours of a widget in the style the system asks for.
struct WidgetLook {
    enum Style: Sendable, Hashable {
        case full
        /// Full colours without a ground, as in StandBy: black behind everything.
        case dark
        /// Only how opaque things are counts: tinted and clear widgets, the Lock Screen, a Mac desktop out of use.
        case oneColour
    }

    let style: Style
    let palette: Palette
    /// The second colour of the one-colour style. The system puts its own in its place.
    var accent = Color.white

    var isFlat: Bool { style == .oneColour }

    init(_ content: WidgetContent, style: Style, isDark: Bool, hasIncreasedContrast: Bool, accent: Color = .white) {
        self.style = style
        self.accent = accent
        let isDark = isDark || style == .dark
        var palette = switch content.state {
        case .weather(let weather):
            Palette(weather.scenery.backdrop, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        case .asleep: Palette.asleep(isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        case .noPlace: Palette(.sun, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        }
        if style == .dark {
            // Drawn for a sky, but there is none.
            palette.words = LinearColor(hex: 0xffffff)
            palette.range = palette.words
            palette.figure = Palette(.rain, isDark: true).figure
        }
        self.palette = palette
    }

    func color(_ ink: WidgetPlan.Ink) -> Color {
        if isFlat {
            return switch ink {
            case .sky, .range, .ink, .onWarning: .white
            case .ink2: .white.opacity(0.78)
            case .blue: accent
            }
        }
        return switch ink {
        case .sky: Color(palette.words)
        case .range: Color(palette.range)
        case .ink: Color(palette.ink)
        case .ink2: Color(palette.ink2)
        case .blue: Color(palette.blue)
        case .onWarning: Color(LinearColor(hex: 0x231300))
        }
    }

    static let warning = Color(LinearColor(hex: 0xffa51f))

    /// Of a line that is as warm as its weather.
    func warmth(_ celsius: Double) -> Color {
        isFlat ? accent : Color(TemperatureScale.color(celsius: celsius))
    }
}

extension Palette {
    /// The dusk in which the frog sleeps, when there is no forecast to colour the sky.
    static func asleep(isDark: Bool, hasIncreasedContrast: Bool = false) -> Palette {
        var palette = Palette(.frost, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        palette.paper = LinearColor(hex: isDark ? 0x0c0e16 : 0xf4f3f7)
        palette.lit = LinearColor(hex: isDark ? 0x24222c : 0xe9dfe1)
        palette.range = LinearColor(hex: 0xf3f2fb)
        palette.figure = [0xffffff, 0xefedfb, 0xe8e4f9].map(LinearColor.init(hex:))
        palette.cast = LinearColor(hex: isDark ? 0 : 0x3a2430)
        palette.sky = isDark
            ? [
                SkyField(x: 0, y: 0, 0x171c30, width: 0.38, height: 0.38),
                SkyField(x: 1, y: 0, 0x1d2440, width: 0.36, height: 0.36),
                SkyField(x: 0.5, y: 0.5, 0x2a3150, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 0.7, 0x333754, width: 0.3, height: 0.3),
                SkyField(x: 0.1, y: 1.05, 0x6a5562, width: 0.42, height: 0.2),
                SkyField(x: 0.9, y: 1.08, 0x4d465c, width: 0.42, height: 0.18),
            ]
            : [
                SkyField(x: 0, y: 0, 0x3d4867, width: 0.38, height: 0.38),
                SkyField(x: 1, y: 0, 0x4a577c, width: 0.36, height: 0.36),
                SkyField(x: 0.5, y: 0.5, 0x5d6a90, width: 0.3, height: 0.3),
                SkyField(x: 1, y: 0.7, 0x6d769b, width: 0.3, height: 0.3),
                SkyField(x: 0.1, y: 1.05, 0xa87f85, width: 0.42, height: 0.2),
                SkyField(x: 0.9, y: 1.08, 0x8a7892, width: 0.42, height: 0.18),
            ]
        return palette
    }
}

extension EnvironmentValues {
    /// The system took the ground away, as in StandBy.
    @Entry var widgetHasGround = true
    /// Stands in for the system's tint on the hidden page.
    @Entry var widgetAccent = Color.white
}
