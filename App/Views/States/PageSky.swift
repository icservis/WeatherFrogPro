import WeatherFrogKit

/// What stands over a page of a phone: a weather, or no weather at all.
enum PageSky: Sendable, Hashable {
    case weather(Backdrop)
    case off

    func palette(isDark: Bool, hasIncreasedContrast: Bool = false) -> Palette {
        switch self {
        case .weather(let backdrop):
            Palette(backdrop, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        case .off:
            .off(isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        }
    }
}

extension Palette {
    /// The dusk of a page without weather.
    static func off(isDark: Bool, hasIncreasedContrast: Bool = false) -> Palette {
        var palette = Palette(.night, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
        palette.paper = LinearColor(hex: isDark ? 0x0c0e16 : 0xf4f3f7)
        palette.lit = LinearColor(hex: isDark ? 0x24222c : 0xe9dfe1)
        palette.sky = isDark ? SkyField.darkDusk : SkyField.dusk
        palette.figure = [0xffffff, 0xefedfb, 0xe8e4f9].map(LinearColor.init(hex:))
        palette.cast = LinearColor(hex: isDark ? 0 : 0x3a2430)
        return palette
    }
}

extension SkyField {
    fileprivate static let dusk = [
        SkyField(x: 0, y: 0, 0x3d4867, width: 0.38, height: 0.38),
        SkyField(x: 1, y: 0, 0x4a577c, width: 0.36, height: 0.36),
        SkyField(x: 0.5, y: 0.5, 0x5d6a90, width: 0.3, height: 0.3),
        SkyField(x: 1, y: 0.7, 0x6d769b, width: 0.3, height: 0.3),
        SkyField(x: 0.1, y: 1.05, 0xa87f85, width: 0.42, height: 0.2),
        SkyField(x: 0.9, y: 1.08, 0x8a7892, width: 0.42, height: 0.18),
    ]

    fileprivate static let darkDusk = [
        SkyField(x: 0, y: 0, 0x171c30, width: 0.38, height: 0.38),
        SkyField(x: 1, y: 0, 0x1d2440, width: 0.36, height: 0.36),
        SkyField(x: 0.5, y: 0.5, 0x2a3150, width: 0.3, height: 0.3),
        SkyField(x: 1, y: 0.7, 0x333754, width: 0.3, height: 0.3),
        SkyField(x: 0.1, y: 1.05, 0x6a5562, width: 0.42, height: 0.2),
        SkyField(x: 0.9, y: 1.08, 0x4d465c, width: 0.42, height: 0.18),
    ]
}
