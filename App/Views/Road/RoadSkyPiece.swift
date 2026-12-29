import CoreGraphics

/// Where the sky of a stop stands over the line of the drive, from the left in every language. It reaches halfway to
/// both neighbours and a little further, so that the skies fade into each other.
struct RoadSkyPiece: Sendable, Hashable {
    let stop: Int
    let left, right: CGFloat
    /// How wide it fades out at each side: into the sky under it, or into the paper beside a stop without weather.
    let leftFade, rightFade: CGFloat

    static let fade: CGFloat = 52

    var width: CGFloat { right - left }

    /// In the order in which they lie on each other. A stop without weather has none.
    static func all(of line: RoadLine) -> [RoadSkyPiece] {
        let stops = line.stops
        return stops.indices.compactMap { index in
            guard stops[index].celsius != nil else { return nil }
            func middle(_ other: Int) -> CGFloat? {
                stops.indices.contains(other) ? line.x((stops[index].share + stops[other].share) / 2) : nil
            }
            // The next one lies on this one and fades by itself, if there is one.
            let next = index + 1
            let fadesOn = stops.indices.contains(next) && stops[next].celsius == nil
            let from = (x: middle(index - 1), fades: index > 0), to = (x: middle(next), fades: fadesOn)
            let (leading, trailing) = line.isMirrored ? (to, from) : (from, to)
            let left = leading.x.map { $0 - fade / 2 } ?? 0
            let right = trailing.x.map { $0 + fade / 2 } ?? line.width
            let most = leading.fades && trailing.fades ? (right - left) / 2 : right - left
            return RoadSkyPiece(
                stop: index, left: left, right: right, leftFade: leading.fades ? min(fade, most) : 0,
                rightFade: trailing.fades ? min(fade, most) : 0)
        }
    }
}
