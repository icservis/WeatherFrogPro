import WeatherFrogKit

/// One of the lines that make the road on Apple's map, with all that decides on how it looks.
///
/// The map draws a line that was changed over those that were there before, so a stretch could end under the light line
/// that it lies on. So none is ever changed: what looks different is another line, and whenever the light one is
/// another, all that lie on it are too.
struct RoadLayer: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        case outline, casing
        case stretch(RoadStretch)
    }

    /// What all lines of a road have in common.
    struct Ground: Sendable, Hashable {
        /// Which trace, counted by whoever makes them: comparing thousands of points each time would be too slow.
        let trace: Int
        /// Where the flat world begins, see `RoadFit`.
        let start: Double
        let isDark: Bool
        /// With more contrast there is a line around the light one.
        let hasOutline: Bool
    }

    let kind: Kind
    let ground: Ground

    /// From the lowest to the highest.
    static func all(of drive: RoadDrive, on ground: Ground) -> [RoadLayer] {
        ((ground.hasOutline ? [.outline] : []) + [.casing] + RoadStretch.all(of: drive).map(Kind.stretch))
            .map { RoadLayer(kind: $0, ground: ground) }
    }
}
