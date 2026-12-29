import CoreGraphics

/// Which stops of the line of the drive get a symbol and degrees, and which a time and a name: only so many that none
/// lies on another.
enum RoadThinning {
    /// The least distance of two symbols with their degrees, and of two times with their names.
    static let signs: CGFloat = 34
    static let names: CGFloat = 62

    /// - Parameters:
    ///   - places: of all stops, along the line.
    ///   - read: comes first, then both ends, then the others in their order.
    static func shown(_ places: [CGFloat], read: Int?, apart: CGFloat) -> Set<Int> {
        guard !places.isEmpty else { return [] }
        var shown: Set<Int> = []
        for index in [read, 0, places.count - 1].compactMap(\.self) + Array(places.indices)
        where places.indices.contains(index) && shown.allSatisfy({ abs(places[$0] - places[index]) >= apart }) {
            shown.insert(index)
        }
        return shown
    }

    /// The middle of a time or a name over the place of its stop: not beyond the sides.
    static func middle(_ place: CGFloat, in width: CGFloat) -> CGFloat { min(max(place, 36), width - 36) }

    /// Where the names stand that are shown: each under its stop, as wide as it is where the ones beside it leave it
    /// the room. Else it goes to where there is some, and only what is still too long is made narrower.
    /// - Parameters:
    ///   - places: of their stops, from left to right.
    ///   - wanted: how wide the names are.
    static func rooms(_ places: [CGFloat], wanted: [CGFloat], in width: CGFloat) -> [ClosedRange<CGFloat>] {
        let air: CGFloat = 2, side: CGFloat = 3
        let own = zip(places, wanted).map { place, wanted in
            let middle = middle(place, in: width), left = side + wanted / 2, right = width - side - wanted / 2
            let seen = left <= right ? min(max(middle, left), right) : width / 2
            return (left: seen - wanted / 2, right: seen + wanted / 2)
        }
        // Half of what lies between two stops belongs to each, but for what the other does not need.
        let borders = zip(zip(own, own.dropFirst()), zip(places, places.dropFirst())).map { names, places in
            let middle = (places.0 + places.1) / 2, first = names.0.right + air, second = names.1.left - air
            return first <= middle ? min(middle, max(first, second)) : max(middle, min(first, second))
        }
        let starts = [side] + borders.map { $0 + air }, ends = borders.map { $0 - air } + [width - side]
        return own.indices.map { index in
            let room = max(0, min(wanted[index], ends[index] - starts[index]))
            let start = min(max(own[index].left, starts[index]), ends[index] - room)
            return start...start + room
        }
    }
}
