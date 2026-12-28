import CoreGraphics

/// The line of the temperatures, which is the edge of the sheet as well.
struct GraphLine: Sendable, Hashable {
    /// The hours that follow each other without a gap.
    let pieces: [[CGPoint]]
    /// How the line rises at every hour.
    private let slopes: [[CGFloat]]

    init(pieces: [[CGPoint]]) {
        self.pieces = pieces.filter { !$0.isEmpty }
        slopes = self.pieces.map(Self.slopes)
    }

    /// The calmest line that stays within half a degree of every hour and never goes past a highest or a lowest one.
    /// The numbers are rounded, so small steps between them would only make it tremble, and a level stretch between
    /// two hills would look cut off. The running hour keeps its own temperature.
    static func calmed(_ temperatures: [Double]) -> [Double] {
        guard temperatures.count > 2 else { return temperatures }
        let peaks = rooms(temperatures)
        var rooms = peaks
        var line = settled(temperatures, in: rooms)
        for _ in 0..<12 {
            // Between two hours the curve can still go a little past them. Then both get less room.
            let points = line.enumerated().map { CGPoint(x: CGFloat($0), y: $1) }
            let slopes = slopes(points)
            var isPast = false
            for index in points.indices.dropLast() {
                let (one, two) = (peaks[index], peaks[index + 1])
                let way = stride(from: CGFloat(0.1), to: 1, by: 0.1).map { part in
                    bend(from: line[index], slopes[index], to: line[index + 1], slopes[index + 1], part)
                }
                let over = (way.max() ?? 0) - max(one.upperBound, two.upperBound)
                let under = min(one.lowerBound, two.lowerBound) - (way.min() ?? 0)
                for hour in [index, index + 1] where hour > 0 && max(over, under) > 0.0005 {
                    let room = rooms[hour]
                    rooms[hour] = over > under
                        ? room.lowerBound...max(room.lowerBound, min(room.upperBound, line[hour]) - over * 1.5)
                        : min(room.upperBound, max(room.lowerBound, line[hour]) + under * 1.5)...room.upperBound
                    isPast = true
                }
            }
            guard isPast else { break }
            line = settled(line, in: rooms)
        }
        return line
    }

    /// Where the line can go at every hour. On a hill that is under its temperature, in a valley over it. One degree
    /// down and up again is mostly the rounding: there it goes half way between the two.
    private static func rooms(_ temperatures: [Double]) -> [ClosedRange<Double>] {
        var rooms: [ClosedRange<Double>] = []
        var turn = (before: 0, now: 0)
        while rooms.count < temperatures.count {
            let (start, value) = (rooms.count, temperatures[rooms.count])
            let end = temperatures[start...].firstIndex { $0 != value } ?? temperatures.count
            let beside = [start > 0 ? temperatures[start - 1] : nil, end < temperatures.count ? temperatures[end] : nil]
                .compactMap(\.self)
            let isHill = beside.allSatisfy { $0 < value }, isValley = beside.allSatisfy { $0 > value }
            let room = value - (isValley ? 0 : 0.5)...value + (isHill ? 0 : 0.5)
            rooms += Array(repeating: room, count: end - start)
            turn = (turn.now, isHill ? 1 : isValley ? -1 : 0)
            if turn.before * turn.now < 0, abs(value - temperatures[start - 1]) <= 1 {
                let middle = (value + temperatures[start - 1]) / 2
                (rooms[start - 1], rooms[start]) = (middle...middle, middle...middle)
            }
        }
        rooms[0] = temperatures[0]...temperatures[0]
        return rooms
    }

    /// Bends as little as it can. Every hour moves to the calmest place between its neighbours, again and again.
    private static func settled(_ start: [Double], in rooms: [ClosedRange<Double>]) -> [Double] {
        var line = zip(start, rooms).map { min(max($0, $1.lowerBound), $1.upperBound) }
        let last = line.count - 1
        for _ in 0..<500 {
            var most = 0.0
            for index in 1...last {
                func value(_ index: Int) -> Double { line[min(max(index, 0), last)] }
                let bend = value(index - 2) - 4 * value(index - 1) + 6 * value(index)
                    - 4 * value(index + 1) + value(index + 2)
                // Beyond the end the last value goes on, so more of the sum is its own there.
                let calmer = line[index] - 1.6 * bend / (index == last ? 3 : 6)
                let next = min(max(calmer, rooms[index].lowerBound), rooms[index].upperBound)
                most = max(most, abs(next - line[index]))
                line[index] = next
            }
            if most < 0.0002 { break }
        }
        return line
    }

    /// The line itself, broken off where an hour is missing.
    var path: CGPath {
        let path = CGMutablePath()
        for (piece, slopes) in zip(pieces, slopes) {
            path.move(to: piece[0])
            // An hour alone is a dot.
            if piece.count == 1 { path.addLine(to: piece[0]) }
            Self.draw(piece, slopes, in: path)
        }
        return path
    }

    /// So long it takes to fade out before a missing hour, and to come back after it.
    static let fade: CGFloat = 12

    /// Where hours are missing, with the way in which the line fades out and comes back. An hour alone keeps its dot.
    var gaps: [ClosedRange<CGFloat>] {
        zip(pieces, pieces.dropFirst()).map { before, after in
            before[before.count - 1].x - Self.inside(before)...after[0].x + Self.inside(after)
        }
    }

    /// Before the first hour and after the last one the same, but nearer to them: there stands the dot.
    var ends: [ClosedRange<CGFloat>] {
        guard let first = pieces.first, let last = pieces.last else { return [] }
        let (start, end) = (first[0].x + Self.inside(first) * 0.6, last[last.count - 1].x - Self.inside(last) * 0.6)
        return [start - 400...start, end...end + 400]
    }

    private static func inside(_ piece: [CGPoint]) -> CGFloat { min(fade, (piece[piece.count - 1].x - piece[0].x) / 3) }

    /// Everything between the line and `floor`.
    /// - Parameter reach: how far it goes on beyond both ends, level.
    func ground(_ floor: CGFloat, reach: CGFloat = 0) -> CGPath {
        let path = CGMutablePath()
        for (index, (piece, slopes)) in zip(pieces, slopes).enumerated() where piece.count > 1 {
            let (first, last) = (piece[0], piece[piece.count - 1])
            let left = first.x - (index == 0 ? reach : 0)
            let right = last.x + (index == pieces.count - 1 ? reach : 0)
            path.move(to: CGPoint(x: left, y: floor))
            path.addLine(to: CGPoint(x: left, y: first.y))
            path.addLine(to: first)
            Self.draw(piece, slopes, in: path)
            path.addLine(to: CGPoint(x: right, y: last.y))
            path.addLine(to: CGPoint(x: right, y: floor))
            path.closeSubpath()
        }
        return path
    }

    /// The upper edge of the sheet from one round corner to the other. It goes on across a gap.
    /// - Parameter reach: how far a sheet that moves goes on beyond both ends, level and without a corner.
    func edge(_ width: CGFloat, reach: CGFloat = 0) -> CGPath {
        let path = CGMutablePath()
        guard let start = pieces.first?.first, let end = pieces.last?.last else { return path }
        let corner: CGFloat = 40
        if reach > 0 {
            path.move(to: CGPoint(x: -reach, y: start.y))
            path.addLine(to: start)
        } else {
            path.move(to: CGPoint(x: 0, y: start.y + corner))
            path.addQuadCurve(to: CGPoint(x: min(corner, start.x), y: start.y), control: CGPoint(x: 0, y: start.y))
        }
        for (piece, slopes) in zip(pieces, slopes) {
            if let from = Optional(path.currentPoint), from != piece[0] {
                let third = (piece[0].x - from.x) / 3
                path.addCurve(
                    to: piece[0], control1: CGPoint(x: from.x + third, y: from.y),
                    control2: CGPoint(x: piece[0].x - third, y: piece[0].y))
            }
            Self.draw(piece, slopes, in: path)
        }
        guard reach == 0 else {
            path.addLine(to: CGPoint(x: width + reach, y: end.y))
            return path
        }
        path.addLine(to: CGPoint(x: max(width - corner, end.x), y: end.y))
        path.addQuadCurve(to: CGPoint(x: width, y: end.y + corner), control: CGPoint(x: width, y: end.y))
        return path
    }

    /// The sheet under its edge.
    func sheet(_ size: CGSize, reach: CGFloat = 0) -> CGPath {
        let path = CGMutablePath()
        path.addPath(edge(size.width, reach: reach))
        path.addLine(to: CGPoint(x: size.width + reach, y: size.height))
        path.addLine(to: CGPoint(x: -reach, y: size.height))
        path.closeSubpath()
        return path
    }

    /// The height of the edge above one place, the line's own where there is one.
    func y(at x: CGFloat) -> CGFloat {
        guard let first = pieces.first?.first, let last = pieces.last?.last else { return 0 }
        if x <= first.x { return first.y }
        if x >= last.x { return last.y }
        var before = first
        for (piece, slopes) in zip(pieces, slopes) {
            if x < piece[0].x {
                return Self.bend(from: before.y, 0, to: piece[0].y, 0, (x - before.x) / (piece[0].x - before.x))
            }
            before = piece[piece.count - 1]
            guard x <= before.x, let next = piece.firstIndex(where: { $0.x >= x }) else { continue }
            guard next > 0 else { return piece[0].y }
            let (from, to) = (piece[next - 1], piece[next])
            let step = to.x - from.x
            return Self.bend(
                from: from.y, slopes[next - 1] * step, to: to.y, slopes[next] * step,
                (x - from.x) / step)
        }
        return last.y
    }

    /// The lowest place of the edge within some width, which is the greatest `y`.
    func lowest(_ range: ClosedRange<CGFloat>) -> CGFloat {
        stride(from: range.lowerBound, through: range.upperBound, by: 1).map(y(at:)).max() ?? y(at: range.lowerBound)
    }

    /// The highest place, which is the least `y`.
    func highest(_ range: ClosedRange<CGFloat>) -> CGFloat {
        stride(from: range.lowerBound, through: range.upperBound, by: 1).map(y(at:)).min() ?? y(at: range.lowerBound)
    }

    private static func bend(from: CGFloat, _ rise: CGFloat, to: CGFloat, _ end: CGFloat, _ t: CGFloat) -> CGFloat {
        let (a, b) = (from + rise / 3, to - end / 3)
        let s = 1 - t
        return s * s * s * from + 3 * s * s * t * a + 3 * s * t * t * b + t * t * t * to
    }

    /// Those with which the curve bends evenly through every hour: its curvature has no steps. Level at both ends,
    /// where the edge of the sheet goes on.
    private static func slopes(_ points: [CGPoint]) -> [CGFloat] {
        guard points.count > 2 else { return points.map { _ in 0 } }
        let steps = zip(points, points.dropFirst()).map { (width: $1.x - $0.x, rise: ($1.y - $0.y) / ($1.x - $0.x)) }
        // Three hours share one equation; what the hour before leaves of it is carried on, and solved from the end.
        var carried = [(share: CGFloat(0), value: CGFloat(0))]
        for index in 1..<points.count - 1 {
            let (before, after) = (steps[index - 1], steps[index])
            let share = after.width / (before.width + after.width)
            let whole = 3 * (share * before.rise + (1 - share) * after.rise)
            let left = 2 - share * carried[index - 1].share
            carried.append(((1 - share) / left, (whole - share * carried[index - 1].value) / left))
        }
        var slopes = points.map { _ in CGFloat(0) }
        for index in carried.indices.dropFirst().reversed() {
            slopes[index] = carried[index].value - carried[index].share * slopes[index + 1]
        }
        return slopes
    }

    private static func draw(_ points: [CGPoint], _ slopes: [CGFloat], in path: CGMutablePath) {
        for index in points.indices.dropFirst() {
            let (from, to) = (points[index - 1], points[index])
            let third = (to.x - from.x) / 3
            path.addCurve(
                to: to, control1: CGPoint(x: from.x + third, y: from.y + slopes[index - 1] * third),
                control2: CGPoint(x: to.x - third, y: to.y - slopes[index] * third))
        }
    }
}
