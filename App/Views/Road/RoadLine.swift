import CoreGraphics

/// The temperature along the road as a line. Only at the stops it says something: between them it is a drawing, and
/// where a stop has no weather it is dotted from the last known one to the next.
struct RoadLine: Sendable, Hashable {
    struct Stop: Sendable, Hashable {
        let share: Double
        /// `nil` without weather.
        let celsius: Double?
    }

    /// In the order of the road, both ends among them.
    let stops: [Stop]
    let width: CGFloat
    /// Where the warmest and the coldest stop stand.
    let top, low: CGFloat
    /// The road begins at the right.
    let isMirrored: Bool

    /// Before the first stop and after the last.
    static let margin: CGFloat = 34
    /// The line covers at least so many degrees, or a change of one would look like a mountain.
    static let leastRange = 6.0

    private let range: ClosedRange<Double>?

    init(stops: [Stop], size: CGSize, isMirrored: Bool = false) {
        self.stops = stops
        width = size.width
        // In a lower band half of what is missing comes from the sky over the line, the rest from the line itself and
        // from the air at the foot.
        let missing = RoadStage.usualBand - size.height
        (top, low) = (88.4 - missing * 0.5, 146 - missing * 0.72)
        self.isMirrored = isMirrored
        let known = stops.compactMap(\.celsius)
        if let coldest = known.min(), let warmest = known.max() {
            let more = max(0, Self.leastRange - (warmest - coldest)) / 2
            range = coldest - more...warmest + more
        } else {
            range = nil
        }
    }

    func x(_ share: Double) -> CGFloat {
        let x = Self.margin + share * (width - 2 * Self.margin)
        return isMirrored ? width - x : x
    }

    func y(_ celsius: Double) -> CGFloat {
        guard let range else { return (top + low) / 2 }
        return low - (celsius - range.lowerBound) / (range.upperBound - range.lowerBound) * (low - top)
    }

    /// The height of the line. Level at each stop, so that it never goes beyond what was forecast. Before the first
    /// known stop and after the last it stays level.
    func y(atShare share: Double) -> CGFloat {
        let known = stops.compactMap { stop in stop.celsius.map { (share: stop.share, y: y($0)) } }
        guard let after = known.firstIndex(where: { $0.share >= share }) else { return known.last?.y ?? y(0) }
        guard after > 0 else { return known[0].y }
        let (from, to) = (known[after - 1], known[after])
        let part = (share - from.share) / (to.share - from.share)
        return from.y + (to.y - from.y) * part * part * (3 - 2 * part)
    }

    func point(_ share: Double) -> CGPoint { CGPoint(x: x(share), y: y(atShare: share)) }

    /// A piece of the line, in steps of about two points.
    func points(_ piece: ClosedRange<Double>) -> [CGPoint] {
        let length = piece.upperBound - piece.lowerBound
        let count = max(1, Int((length * (width - 2 * Self.margin) / 2).rounded(.up)))
        return (0...count).map { point(piece.lowerBound + length * Double($0) / Double(count)) }
    }

    /// How much further down the degrees under a stop stand, so that a line that falls steeply beside them does not
    /// run through them.
    func drop(at spot: CGPoint) -> CGFloat {
        let half: CGFloat = 14, middle = spot.x + 2
        let beside = points(0...1).filter { abs($0.x - middle) <= half }.map(\.y).max() ?? spot.y
        return min(max(0, beside - spot.y - 10.5), 16)
    }

    /// Where it is dotted.
    var gaps: [ClosedRange<Double>] {
        let known = [0] + stops.indices.filter { stops[$0].celsius != nil } + [stops.count - 1]
        return zip(known, known.dropFirst()).compactMap { from, to in
            let hasGap = stops.indices.contains(from) && stops[from...to].contains { $0.celsius == nil }
            return hasGap ? stops[from].share...stops[to].share : nil
        }
    }

    /// The stop that a finger means.
    func stop(at x: CGFloat) -> Int? {
        stops.indices.min { abs(self.x(stops[$0].share) - x) < abs(self.x(stops[$1].share) - x) }
    }
}
