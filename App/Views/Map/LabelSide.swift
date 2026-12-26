import CoreGraphics

/// A place on the map: its point there, and how much room its name and temperature take.
struct PlaceSpot<ID: Hashable> {
    let id: ID
    let point: CGPoint
    let label: CGSize
}

/// On which side of its point a place has its label, so that no label lies on another or is cut.
enum LabelSide: Hashable {
    case trailing, leading
    /// No room: the point alone.
    case none
    /// The point has come to lie on Apple's mark, which must stay readable. It is back once the map is moved.
    case hidden

    /// From the middle of the point to the label.
    static let gap: CGFloat = 15
    private static let dot: CGFloat = 18
    private static let pin: CGFloat = 24
    private static let margin: CGFloat = 8

    static func isPin(_ point: CGPoint, on mark: CGRect) -> Bool { square(point, pin).intersects(mark) }

    private static func square(_ center: CGPoint, _ size: CGFloat) -> CGRect {
        CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
    }

    /// - Parameters:
    ///   - spots: those that come first get their room first.
    ///   - pin: the marked point, which is larger.
    ///   - free: what no label may cover.
    ///   - mark: Apple's, which no point may cover either.
    static func sides<ID: Hashable>(
        of spots: [PlaceSpot<ID>], pin: CGPoint?, free: [CGRect], mark: CGRect = .null, width: CGFloat
    ) -> [ID: LabelSide] {
        var sides: [ID: LabelSide] = [:]
        for spot in spots where square(spot.point, dot).intersects(mark) { sides[spot.id] = .hidden }
        let spots = spots.filter { sides[$0.id] == nil }
        // Labels keep some air to it. So close a point is still as easy to see as the mark.
        let free = free + [mark.insetBy(dx: -12, dy: -8)]
        var taken = spots.map { square($0.point, dot) }
        if let pin { taken.append(square(pin, Self.pin)) }
        for (index, spot) in spots.enumerated() {
            let own = taken[index]
            func frame(at x: CGFloat) -> CGRect? {
                let frame = CGRect(
                    x: x, y: spot.point.y - spot.label.height / 2, width: spot.label.width, height: spot.label.height)
                // Its own point is beside it by nature. Another one on the very same spot is covered by it.
                let hasRoom = !(taken + free).contains { $0 != own && $0.intersects(frame) }
                return hasRoom && frame.minX >= margin && frame.maxX <= width - margin ? frame : nil
            }
            if let frame = frame(at: spot.point.x + gap) {
                sides[spot.id] = .trailing
                taken.append(frame)
            } else if let frame = frame(at: spot.point.x - gap - spot.label.width) {
                sides[spot.id] = .leading
                taken.append(frame)
            } else {
                sides[spot.id] = LabelSide.none
            }
        }
        return sides
    }
}
