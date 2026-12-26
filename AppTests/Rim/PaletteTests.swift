import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

/// Contrast as WCAG counts it, from the colours and the fields the views draw with.
struct PaletteTests {
    struct Look: Sendable, CustomTestStringConvertible {
        let backdrop: Backdrop
        let isDark: Bool

        var palette: Palette { Palette(backdrop, isDark: isDark) }
        var testDescription: String { "\(backdrop), \(isDark ? "dark" : "light")" }

        static let all = Backdrop.allCases.flatMap { backdrop in
            [Look(backdrop: backdrop, isDark: false), Look(backdrop: backdrop, isDark: true)]
        }
    }

    /// The first screen of the chosen picture.
    private static let stage = Stage(size: CGSize(width: 402, height: 874), safeTop: 62, header: 82.5)

    private func sky(_ palette: Palette, _ x: CGFloat, _ y: CGFloat) -> LinearColor {
        SkyField.light(of: palette.sky, x: x / Self.stage.size.width, y: y / Self.stage.rim)
    }

    @Test(arguments: Look.all)
    func theNumberStandsOutFromTheSkyBehindIt(_ look: Look) {
        let palette = look.palette
        let texts = switch look.backdrop {
        case .sun, .cloud: ["0°", "8°", "14°", "21°", "28°"]
        case .heat: ["28°", "30°", "38°", "40°", "104°"]
        case .rain: ["0°", "9°", "14°", "28°"]
        case .night: ["0°", "8°", "16°", "28°"]
        case .frost: ["−4°", "−14°", "−23°", "−40°", "8°", "28°"]
        }
        var worst = (ratio: Double.infinity, place: "")
        for text in texts {
            let figure = TemperatureFigure.fitting(
                text, height: Self.stage.figureRoom, line: Self.stage.line, beside: 68)
            let top = Self.stage.rim - Self.stage.foot - figure.height
            for y in stride(from: CGFloat(1), to: figure.height, by: 3) {
                let color = color(palette.figure, at: y / figure.height)
                for x in stride(from: CGFloat(1), to: figure.width, by: 3)
                where figure.outline.contains(CGPoint(x: x, y: y)) || figure.ring.contains(CGPoint(x: x, y: y)) {
                    let ratio = contrast(color, sky(palette, Stage.margin + x, top + y))
                    if ratio < worst.ratio { worst = (ratio, "\(text) at \(x), \(y)") }
                }
            }
        }
        #expect(worst.ratio >= 3, "\(worst)")
    }

    private func color(_ figure: [LinearColor], at y: CGFloat) -> LinearColor {
        let stops = Palette.figureStops
        let upper = y < stops[1] ? 1 : 2
        let share = (y - stops[upper - 1]) / (stops[upper] - stops[upper - 1])
        func mix(_ part: KeyPath<LinearColor, Double>) -> Double {
            let from = figure[upper - 1][keyPath: part]
            return from + (figure[upper][keyPath: part] - from) * share
        }
        return LinearColor(red: mix(\.red), green: mix(\.green), blue: mix(\.blue))
    }

    @Test(arguments: Look.all)
    func theWordsAreReadableOnTheSky(_ look: Look) {
        let palette = look.palette
        let stage = Self.stage
        var worst = Double.infinity
        for y in stride(from: stage.headerTop, through: stage.headerTop + stage.header, by: 4) {
            for x in stride(from: Stage.margin, through: stage.size.width - Stage.margin, by: 6) {
                worst = min(worst, contrast(palette.words, sky(palette, x, y)))
            }
        }
        #expect(worst >= 4.5)
    }

    /// Large and bold, so 3:1 is enough.
    @Test(arguments: Look.all)
    func highAndLowAreReadableOnTheSky(_ look: Look) {
        let palette = look.palette
        let foot = Self.stage.rim - Self.stage.foot
        var worst = Double.infinity
        for y in stride(from: foot - 100, through: foot, by: 4) {
            for x in stride(from: CGFloat(150), through: 390, by: 6) {
                worst = min(worst, contrast(palette.range, sky(palette, x, y)))
            }
        }
        #expect(worst >= 3)
    }

    @Test(arguments: Look.all)
    func textIsReadableOnTheSheet(_ look: Look) {
        let palette = look.palette
        for ground in [palette.paper, palette.lit] {
            for (name, text) in [("ink", palette.ink), ("ink2", palette.ink2), ("blue", palette.blue)] {
                let ratio = contrast(text, ground)
                #expect(ratio >= 4.5, "\(name) \(ratio)")
            }
        }
    }

    /// The highest field lies 62 under the sheet's edge, where 62 of the 300 points from `lit` to `paper` are
    /// done. At the edge itself the second ink would fall just short in light rain and at night.
    @Test(arguments: Look.all)
    func textIsReadableInAWell(_ look: Look) {
        let palette = look.palette
        for sheet in [palette.paper, lay(palette.paper, 62.0 / 300, on: palette.lit)] {
            let ground = lay(palette.well, palette.wellOpacity, on: sheet)
            for (name, text) in [("ink", palette.ink), ("ink2", palette.ink2)] {
                let ratio = contrast(text, ground)
                #expect(ratio >= 4.5, "\(name) \(ratio)")
            }
            // Only symbols are blue there.
            #expect(contrast(palette.blue, ground) >= 3)
        }
    }

    /// The system mixes a thin colour with its ground as sRGB, not as light.
    private func lay(_ color: LinearColor, _ opacity: Double, on ground: LinearColor) -> LinearColor {
        func mix(_ part: KeyPath<LinearColor, Double>) -> Double {
            func encoded(_ value: Double) -> Double {
                value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
            }
            let value = encoded(color[keyPath: part]) * opacity + encoded(ground[keyPath: part]) * (1 - opacity)
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return LinearColor(red: mix(\.red), green: mix(\.green), blue: mix(\.blue))
    }

    @Test(arguments: Look.all)
    func increasedContrastDarkensTheSecondInkAndDrawsOutlines(_ look: Look) throws {
        let palette = Palette(look.backdrop, isDark: look.isDark, hasIncreasedContrast: true)
        #expect(palette.ink2 == palette.ink)
        // It runs between the sheet and the sky, and around the capsule on the sheet.
        for ground in [palette.paper, palette.lit] {
            #expect(try contrast(#require(palette.outline), ground) >= 3)
        }
        #expect(look.palette.ink2 != look.palette.ink)
        #expect(look.palette.outline == nil)
    }

    private func contrast(_ one: LinearColor, _ other: LinearColor) -> Double {
        let (a, b) = (luminance(one), luminance(other))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func luminance(_ color: LinearColor) -> Double {
        0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue
    }
}
