import CoreGraphics
import Testing
import WeatherFrogKit

/// Contrast as WCAG counts it, over the sky of a page without weather.
struct PageSkyTests {
    private func luminance(_ color: LinearColor) -> Double {
        0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue
    }

    private func contrast(_ one: LinearColor, _ other: LinearColor) -> Double {
        let (a, b) = (luminance(one) + 0.05, luminance(other) + 0.05)
        return max(a, b) / min(a, b)
    }

    /// The words reach down to half of the sky at the largest texts, the signs to its lower tenth.
    @Test(arguments: [false, true])
    func wordsAndSignsStandOutFromTheDusk(isDark: Bool) {
        let palette = PageSky.off.palette(isDark: isDark)
        for x in stride(from: 0.05, through: 0.95, by: 0.05) {
            for y in stride(from: 0.1, through: 0.6, by: 0.05) {
                #expect(contrast(palette.words, SkyField.light(of: palette.sky, x: x, y: y)) >= 4.5, "\(x) \(y)")
            }
            for y in stride(from: 0.55, through: 0.9, by: 0.05) {
                let foot = palette.figure[2]
                #expect(contrast(foot, SkyField.light(of: palette.sky, x: x, y: y)) >= 3, "\(x) \(y)")
            }
        }
        for paper in [palette.paper, palette.lit] {
            #expect(contrast(palette.ink, paper) >= 7)
            #expect(contrast(palette.blue, paper) >= 4.5)
        }
    }

    /// Without weather to paint, too, the words of its page can be read on its colours.
    @Test(arguments: Backdrop.allCases, [false, true])
    func wordsStandOutFromTheCalmColours(backdrop: Backdrop, isDark: Bool) {
        let palette = PageSky.weather(backdrop).palette(isDark: isDark), calm = palette.sky
        for x in stride(from: 0.05, through: 0.95, by: 0.1) {
            for y in stride(from: 0.02, through: 0.7, by: 0.04) {
                #expect(contrast(palette.words, SkyField.light(of: calm, x: x, y: y)) >= 4.5, "\(x) \(y)")
            }
            // The number runs from a third of the sky almost to the rim, and changes its colour on the way.
            let places = [(palette.figure[0], 0.3...0.5), (palette.figure[1], 0.55...0.75),
                (palette.figure[2], 0.8...0.95), (palette.range, 0.5...0.85)]
            for (ink, place) in places {
                for y in stride(from: place.lowerBound, through: place.upperBound, by: 0.05) {
                    #expect(contrast(ink, SkyField.light(of: calm, x: x, y: y)) >= 3, "\(x) \(y)")
                }
            }
        }
    }

    @Test func aWeatherKeepsItsOwnColours() {
        #expect(PageSky.weather(.rain).palette(isDark: false) == Palette(.rain, isDark: false))
        #expect(PageSky.off.palette(isDark: false).clock == .dark)
    }
}
