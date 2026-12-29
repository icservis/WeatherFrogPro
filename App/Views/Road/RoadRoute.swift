import SwiftUI
import WeatherFrogKit

/// The road as it is drawn, whoever draws it: the light line under it and the coloured one.
enum RoadRoute {
    static let casing: CGFloat = 11
    static let line: CGFloat = 6.5
    /// With more contrast there is a dark line around the light one.
    static let outline: CGFloat = 14
}

extension View {
    /// With more contrast a thin line around a dot of the road.
    func roadOutline(_ palette: Palette) -> some View {
        overlay {
            if let outline = palette.outline { Circle().inset(by: -1.5).strokeBorder(Color(outline), lineWidth: 1.5) }
        }
    }
}

/// A stop on the road. The one that is read is blue and larger.
struct RoadDot: View {
    let hazard: RoadHazard?
    let isSmall: Bool
    let palette: Palette

    var body: some View {
        let size: CGFloat = isSmall ? 10 : 14
        Circle()
            .fill(.white)
            .overlay { Circle().strokeBorder(palette.road(hazard), lineWidth: isSmall ? 3 : 4) }
            .roadOutline(palette)
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
    }
}

/// Where one is, or the stop that is read.
struct RoadReadDot: View {
    let palette: Palette

    var body: some View {
        Circle()
            .fill(Color(palette.blue))
            .overlay { Circle().strokeBorder(.white, lineWidth: 4) }
            .roadOutline(palette)
            .frame(width: 22, height: 22)
            .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
    }
}
