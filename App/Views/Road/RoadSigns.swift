import CoreGraphics

/// Where the signs of the stops stand beside the road, so that none lies on it, on another or under what floats over
/// the map. Points on the screen, counted from the left also where the page is mirrored.
enum RoadSigns {
    struct Spot<ID: Hashable> {
        let id: ID
        let point: CGPoint
        /// Of the sign, which is as wide as its words, with the line around the one that is read.
        let sign: CGSize
    }

    struct Room: Sendable, Hashable {
        /// No sign leaves it.
        let frame: CGRect
        /// The head of the page, the frog and Apple's mark.
        let taken: [CGRect]
        /// The page begins at the right, and so do the signs.
        let isMirrored: Bool
    }

    /// From one sign to another.
    static let air: CGFloat = 3
    /// The line around the one that is read.
    static let ring: CGFloat = 2.5
    /// From the middle of the road to its edge.
    static let halfRoad: CGFloat = RoadRoute.casing / 2

    /// - Parameters:
    ///   - spots: in the order of the road.
    ///   - read: gets its room first, then both ends, then the others.
    /// - Returns: only those for which there is room. For the one that is read less is asked.
    static func places<ID: Hashable>(
        of spots: [Spot<ID>], read: ID?, road: [CGPoint], in room: Room, isSmall: Bool
    ) -> [ID: CGRect] {
        let reach = room.frame.insetBy(dx: -halfRoad, dy: -halfRoad)
        let pieces = zip(road, road.dropFirst()).filter { box($0, $1).meets(reach) }
        var order = spots.filter { $0.id == read }
        for spot in [spots.first, spots.last].compactMap(\.self) + spots
        where !order.contains(where: { $0.id == spot.id }) { order.append(spot) }

        var places: [ID: CGRect] = [:]
        for spot in order {
            // The line around the one that is read grows outwards: its paper stands as near as that of the others.
            let isRead = spot.id == read, line = isRead ? ring : 0
            let others = spots.filter { $0.id != spot.id }.map(\.point)
            // To the sides as far as the room goes.
            let left = room.frame.minX + spot.sign.width / 2 - spot.point.x
            let right = room.frame.maxX - spot.sign.width / 2 - spot.point.x
            let free = tries(spot.sign, gap: (isSmall ? 20 : 22) - line, line: line, isMirrored: room.isMirrored)
                .map { abs($0.dy) < 32 ? $0 : CGVector(dx: max(left, min(right, $0.dx)), dy: $0.dy) }
                .map { step in
                    CGRect(
                        x: spot.point.x + step.dx - spot.sign.width / 2,
                        y: spot.point.y + step.dy - spot.sign.height / 2,
                        width: spot.sign.width, height: spot.sign.height)
                }
                .filter { sign in
                    let wide = sign.insetBy(dx: -air, dy: -air)
                    return room.frame.contains(sign) && !room.taken.contains { $0.intersects(sign) }
                        && !places.values.contains { $0.intersects(wide) }
                }
            func near(_ sign: CGRect) -> CGRect { sign.insetBy(dx: -halfRoad, dy: -halfRoad) }
            let place = free.first { sign in
                !sign.isNearer(to: others, than: spot.point)
                    && !pieces.contains { near(sign).isCrossed(from: $0, to: $1) }
            }
            // Its line tells whose it is, so it may stand near another stop, and rather on the road than nowhere.
            let anyway = isRead && room.frame.contains(spot.point)
            func crossed(_ sign: CGRect) -> Int { pieces.count { near(sign).isCrossed(from: $0, to: $1) } }
            places[spot.id] = place ?? (anyway ? free.min { crossed($0) < crossed($1) } : nil)
        }
        return places
    }

    /// From the stop to the middle of its sign: beside it, a little higher or lower, further out, below and above, and
    /// where a road that goes across leaves nothing there, further up and down and to the sides.
    private static func tries(_ sign: CGSize, gap: CGFloat, line: CGFloat, isMirrored: Bool) -> [CGVector] {
        let first: CGFloat = isMirrored ? -1 : 1
        func bothSides(_ across: CGFloat, _ down: CGFloat) -> [CGVector] {
            [CGVector(dx: first * across, dy: down), CGVector(dx: -first * across, dy: down)]
        }
        let far = sign.width / 2 + gap
        let beside = bothSides(far, 0) + bothSides(far, -14) + bothSides(far, 14) + bothSides(far + 22, 0)
            + bothSides(far + 10, -22)
        // Larger words make a higher sign.
        let over = max(32, sign.height / 2 - line + 15)
        let near = beside + [CGVector(dx: 0, dy: over), CGVector(dx: 0, dy: -over)]
        var further: [CGVector] = []
        for more: CGFloat in [0, 10, 22, 36] {
            for part: CGFloat in [0, 0.25, 0.5] {
                let across = part * sign.width, down = over + more
                further += bothSides(across, down) + bothSides(across, -down)
            }
        }
        return near + further
    }

    private static func box(_ one: CGPoint, _ other: CGPoint) -> CGRect {
        CGRect(
            x: min(one.x, other.x), y: min(one.y, other.y), width: abs(one.x - other.x), height: abs(one.y - other.y))
    }
}

extension CGRect {
    /// Also for the box of a level or an upright line, which has no width or no height.
    fileprivate func meets(_ other: CGRect) -> Bool {
        minX <= other.maxX && maxX >= other.minX && minY <= other.maxY && maxY >= other.minY
    }

    /// Whether one of the points is clearly nearer to a sign than its own, by the line along the middle of the sign:
    /// what stands beside it at its height is what one takes it for. Between two that lie on each other nobody can
    /// tell.
    func isNearer(to others: [CGPoint], than own: CGPoint) -> Bool {
        let middle = insetBy(dx: min(width, height) / 2, dy: height / 2), distance = middle.distance(to: own)
        return others.contains { middle.distance(to: $0) < distance - 4 }
    }

    /// 0 for a point within.
    func distance(to point: CGPoint) -> CGFloat {
        hypot(max(minX - point.x, 0, point.x - maxX), max(minY - point.y, 0, point.y - maxY))
    }

    /// Whether a straight line runs through it.
    func isCrossed(from start: CGPoint, to end: CGPoint) -> Bool {
        // The part of the line that is left once it is cut at each of the four sides.
        var (first, last): (CGFloat, CGFloat) = (0, 1)
        for (from, to, low, high) in [(start.x, end.x, minX, maxX), (start.y, end.y, minY, maxY)] {
            let way = to - from
            if way == 0 {
                if from <= low || from >= high { return false }
                continue
            }
            let (one, other) = ((low - from) / way, (high - from) / way)
            first = max(first, min(one, other))
            last = min(last, max(one, other))
            if first >= last { return false }
        }
        return true
    }
}
