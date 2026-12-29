import Testing
import WeatherFrogKit

/// 3 : 1 is asked of a colour that says something. These come from the chosen drawing, and some do not reach it.
struct RoadColorsTests {
    private func tooPale(on ground: LinearColor) -> Set<RoadHazard> {
        Set(RoadHazard.allCases.filter { $0.color.contrast(ground) < 3 })
    }

    @Test func inTheDarkAllOfThemStandOut() {
        #expect(tooPale(on: Palette.road(isDark: true).paper).isEmpty)
        // The casing lets a little of a dark map through.
        #expect(tooPale(on: LinearColor(hex: 0x131f20)).isEmpty)
    }

    @Test func byDayTheseDoNot() {
        #expect(tooPale(on: LinearColor(hex: 0xffffff)) == [.dry, .ice, .storm])
        #expect(tooPale(on: Palette.road(isDark: false).paper) == [.dry, .fog, .ice, .storm])
    }

    /// The lines around the dots and the road, and darker symbols, are for those who ask for more contrast.
    @Test func withMoreContrastWhatIsPaleHasALineAround() throws {
        let palette = Palette.road(isDark: false, hasIncreasedContrast: true), white = LinearColor(hex: 0xffffff)
        let outline = try #require(palette.outline)
        #expect(outline.contrast(white) >= 3 && RoadHazard.allCases.allSatisfy { outline.contrast($0.color) >= 3 })
        let signs = palette.onSigns
        #expect([signs.cloud, signs.sun, signs.moon, signs.star, signs.drop].allSatisfy { $0.contrast(white) >= 3 })
        let usual = Palette.road(isDark: false)
        #expect(usual.onSigns == usual)
    }

    @Test func theSunStandsOutOnTheSkyOfAHotDay() {
        let usual = Palette.road(isDark: false), sky = LinearColor(hex: 0xfbe09a)
        #expect(usual.onSkies(isHot: true).sun.contrast(sky) >= 3 && usual.onSkies(isHot: false).sun.contrast(sky) < 2)
    }
}
