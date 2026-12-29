import SwiftUI
import WeatherFrogKit

extension RoadHazard {
    /// Its colour on the map and in the line, the same by day and in the dark. It never says anything alone: the signs
    /// have symbols.
    var color: LinearColor {
        switch self {
        case .dry: LinearColor(hex: 0x35b457)
        case .fog: LinearColor(hex: 0x8795a1)
        case .rain: LinearColor(hex: 0x1f8bea)
        case .snow: LinearColor(hex: 0x7f5cf0)
        case .ice: LinearColor(hex: 0x27b8c9)
        case .storm: LinearColor(hex: 0xe0a100)
        }
    }
}

extension Palette {
    /// The colours of the page, whatever the weather on the way.
    static func road(isDark: Bool, hasIncreasedContrast: Bool = false) -> Palette {
        Palette(.cloud, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast)
    }

    func road(_ hazard: RoadHazard?) -> Color { Color(hazard?.color ?? ink2) }

    /// Under the coloured line, a little wider.
    var roadCasing: Color { isDark ? .black.opacity(0.55) : .white }

    /// Of the cross and the capsule, and of the signs. Not glass, so that they can be read on any map.
    /// - Parameter isSolid: with less transparency. With more contrast they are so too.
    func headGround(isSolid: Bool = false) -> Color { ground(isSolid ? 1 : isDark ? 0.92 : 0.94) }
    func signGround(isSolid: Bool = false) -> Color { ground(isSolid ? 1 : isDark ? 0.95 : 0.96) }

    private func ground(_ strength: Double) -> Color {
        (isDark ? Color(white: 0.16) : .white).opacity(outline == nil ? strength : 1)
    }

    /// For the symbols on the signs. With more contrast by day the clouds and the sun are darker on their white.
    var onSigns: Palette {
        guard outline != nil, !isDark else { return self }
        var palette = self
        palette.cloud = LinearColor(hex: 0x647b92)
        palette.sun = LinearColor(hex: 0xb56a00)
        palette.star = moon
        return palette
    }

    /// For the symbols on the skies of the line of the drive, where those of the sheet are lost.
    /// - Parameter isHot: the sky is as yellow as the sun.
    func onSkies(isHot: Bool) -> Palette {
        var palette = self
        palette.cloud = LinearColor(hex: 0xffffff)
        palette.sun = LinearColor(hex: isHot && !isDark && outline == nil ? 0xc85a00 : 0xffb800)
        palette.drop = LinearColor(hex: 0x9bd4ff)
        return palette
    }
}
