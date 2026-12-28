import SwiftUI
import WeatherFrogKit

/// All colours of a page, chosen by the weather behind it.
struct Palette: Sendable, Hashable {
    /// The sheet: `lit` at its upper edge, `paper` below.
    var paper, lit: LinearColor
    /// The calm colours of the sky, as soft fields of light, for where its weather is not painted.
    var sky: [SkyField]
    /// Text on the sky.
    var words: LinearColor
    /// The big temperature at its cap line, at 0.6 of its height and at its foot, and its shadow.
    var figure: [LinearColor]
    var shade: LinearColor
    /// High and low beside the big temperature.
    var range: LinearColor
    /// Text on the sheet.
    var ink, ink2, blue: LinearColor
    /// Weather on the sheet.
    var rain, sun, cloud, drop, moon, star: LinearColor
    /// The frog's shadow on the sheet.
    var cast: LinearColor
    var castOpacity: Double
    /// The ground of fields and wide buttons, laid thinly on the sheet.
    var well: LinearColor
    var wellOpacity: Double
    /// Drawn around the sheet and the capsule with increased contrast.
    var outline: LinearColor?
    var isDark: Bool

    static let figureStops = [0, 0.6, 1.0]
    /// What dims the page under a raised sheet, the same over every weather.
    static let scrim = LinearColor(hex: 0x040c18)
    static let scrimOpacity = 0.3

    init(_ backdrop: Backdrop, isDark: Bool, hasIncreasedContrast: Bool = false) {
        let own = isDark ? BackdropColors.dark(backdrop) : BackdropColors.light(backdrop)
        paper = LinearColor(hex: own.paper)
        lit = LinearColor(hex: own.lit)
        sky = SkyField.calm(backdrop, isDark: isDark)
        words = LinearColor(hex: own.words)
        figure = own.figure.map(LinearColor.init(hex:))
        range = LinearColor(hex: own.range)
        let shade: UInt32 = switch backdrop {
        case .heat: 0x7a2c00
        case .rain: 0x0d2622
        case .sun, .night, .frost, .cloud: 0x0a2a63
        }
        self.shade = LinearColor(hex: shade)

        ink = LinearColor(hex: isDark ? 0xf3f6f8 : 0x0d1a26)
        ink2 = hasIncreasedContrast ? ink : LinearColor(hex: isDark ? 0xa9b5c0 : 0x4d5b68)
        blue = LinearColor(hex: isDark ? 0x6fbcff : 0x085bb5)
        rain = LinearColor(hex: isDark ? 0x3f9df2 : 0x3d9bf0)
        sun = LinearColor(hex: isDark ? 0xffc531 : 0xf9ab00)
        cloud = LinearColor(hex: isDark ? 0xc4d3e2 : 0x8ba9c6)
        drop = LinearColor(hex: isDark ? 0x5ab6ff : 0x1f8bea)
        moon = LinearColor(hex: isDark ? 0xd4dbff : 0x6c7ce0)
        star = LinearColor(hex: isDark ? 0xa9b6ff : 0x97a3f0)
        cast = LinearColor(hex: own.cast)
        castOpacity = isDark ? 0.8 : 0.34
        well = isDark ? LinearColor(hex: 0xffffff) : ink
        wellOpacity = isDark ? 0.09 : 0.075
        outline = hasIncreasedContrast ? ink : nil
        self.isDark = isDark
    }
}

extension Palette {
    /// The appearance whose clock can be read on the sky: where the words are white, the sky is dark.
    var clock: ColorScheme {
        0.2126 * words.red + 0.7152 * words.green + 0.0722 * words.blue > 0.5 ? .dark : .light
    }

    /// Words and signs on the glass that lies on the sky.
    /// - Parameter isClear: the sky shows through. Otherwise the glass is paper.
    func inkOnSky(isClear: Bool) -> LinearColor { isClear ? words : ink }

    /// The blue is made for the paper. On that glass it can be read where the sky is as light or as dark as the paper.
    var isBlueOnSky: Bool { isDark == (clock == .dark) }
}

/// The colours that differ from one backdrop to the next, as sRGB.
private struct BackdropColors {
    var paper, lit, words, range: UInt32
    var figure: [UInt32]
    var cast: UInt32

    static func light(_ backdrop: Backdrop) -> BackdropColors {
        switch backdrop {
        case .sun:
            BackdropColors(
                paper: 0xfffcf5, lit: 0xffefd2, words: 0x062a52, range: 0x08479b,
                figure: [0x0a3a92, 0x1257bd, 0x1c67cf], cast: 0x7a3f00)
        case .heat:
            BackdropColors(
                paper: 0xfffaeb, lit: 0xffeebd, words: 0x4a1c02, range: 0xb93600,
                figure: [0x8a1d00, 0xac3000, 0xbf3d00], cast: 0x8a4300)
        case .rain:
            BackdropColors(
                paper: 0xf2f6f5, lit: 0xd5e0dd, words: 0xffffff, range: 0xf4faf8,
                figure: [0xffffff, 0xeef8f5, 0xd3e8e3], cast: 0x10302c)
        case .night:
            BackdropColors(
                paper: 0xf3f2f9, lit: 0xe6dade, words: 0xffffff, range: 0xeef0ff,
                figure: [0xffffff, 0xe9e6ff, 0xc9c0f2], cast: 0x2a1a3c)
        case .frost:
            BackdropColors(
                paper: 0xf3f5fb, lit: 0xe6e2ee, words: 0xffffff, range: 0xf6f8ff,
                figure: [0xffffff, 0xf5f7ff, 0xeef1ff], cast: 0x6b3300)
        case .cloud:
            BackdropColors(
                paper: 0xf5f6f7, lit: 0xe3e7ea, words: 0x14283a, range: 0x2f4c64,
                figure: [0x1d3448, 0x2f4c64, 0x456279], cast: 0x1c2a36)
        }
    }

    static func dark(_ backdrop: Backdrop) -> BackdropColors {
        switch backdrop {
        case .sun:
            BackdropColors(
                paper: 0x0b1420, lit: 0x1f2f42, words: 0xffffff, range: 0xfff4da,
                figure: [0xffffff, 0xfff5dc, 0xffe8b8], cast: 0)
        case .heat:
            BackdropColors(
                paper: 0x170e08, lit: 0x43260f, words: 0x3a1400, range: 0x6c1b00,
                figure: [0x561200, 0x701c00, 0x842700], cast: 0)
        case .rain:
            BackdropColors(
                paper: 0x0c1413, lit: 0x22302e, words: 0xffffff, range: 0xeef7f4,
                figure: [0xffffff, 0xeef8f5, 0xd3e8e3], cast: 0)
        case .night:
            BackdropColors(
                paper: 0x090c17, lit: 0x2a1f27, words: 0xffffff, range: 0xeef0ff,
                figure: [0xffffff, 0xe9e6ff, 0xc9c0f2], cast: 0)
        case .frost:
            BackdropColors(
                paper: 0x0b101a, lit: 0x292638, words: 0xffffff, range: 0xf6f8ff,
                figure: [0xffffff, 0xeef3ff, 0xcfd6f5], cast: 0)
        case .cloud:
            BackdropColors(
                paper: 0x0e1318, lit: 0x252c33, words: 0xffffff, range: 0xeef2f6,
                figure: [0xffffff, 0xeef2f6, 0xcfd8e0], cast: 0)
        }
    }
}

extension LinearColor {
    /// From an sRGB value such as 0xff8a12.
    init(hex: UInt32) {
        func linear(_ shift: UInt32) -> Double {
            let value = Double((hex >> shift) & 0xff) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        self.init(red: linear(16), green: linear(8), blue: linear(0))
    }
}

extension Color {
    init(_ light: LinearColor) {
        self.init(.sRGBLinear, red: light.red, green: light.green, blue: light.blue)
    }
}
