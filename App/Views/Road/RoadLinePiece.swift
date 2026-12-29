import WeatherFrogKit

/// A piece of the line of the drive: in one colour, and drawn through or dotted.
struct RoadLinePiece: Sendable, Hashable {
    let shares: ClosedRange<Double>
    let hazard: RoadHazard?
    /// There a stop has no weather, so the way of the line is not known.
    let isDotted: Bool

    /// - Parameter gaps: in the order of the road, see `RoadLine.gaps`.
    static func all(of stretches: [RoadStretch], gaps: [ClosedRange<Double>]) -> [RoadLinePiece] {
        stretches.flatMap { stretch in
            var pieces: [RoadLinePiece] = []
            var end = stretch.shares.lowerBound
            func add(to next: Double, isDotted: Bool) {
                guard next > end else { return }
                pieces.append(RoadLinePiece(shares: end...next, hazard: stretch.hazard, isDotted: isDotted))
                end = next
            }
            for gap in gaps where gap.overlaps(stretch.shares) {
                add(to: gap.lowerBound, isDotted: false)
                add(to: min(gap.upperBound, stretch.shares.upperBound), isDotted: true)
            }
            add(to: stretch.shares.upperBound, isDotted: false)
            return pieces
        }
    }
}
