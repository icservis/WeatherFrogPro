import CoreGraphics

/// The line of the temperatures, which is the edge of the sheet as well.
struct GraphLine: Sendable, Hashable {
    /// The hours that follow each other without a gap.
    let pieces: [[CGPoint]]

    init(pieces: [[CGPoint]]) {
        self.pieces = pieces.filter { !$0.isEmpty }
    }

    /// The calmest line that stays within half a degree of every hour. The numbers are rounded, so small
    /// steps between them would only make it tremble. The running hour keeps its own temperature.
    static func calmed(_ temperatures: [Double]) -> [Double] {
        guard temperatures.count > 2 else { return temperatures }
        var line = temperatures
        let last = line.count - 1
        // After some fifty rounds nothing moves by a hundredth of a degree any more.
        for _ in 0..<60 {
            for index in 1...last {
                func value(_ index: Int) -> Double { line[min(max(index, 0), last)] }
                let bend = value(index - 2) - 4 * value(index - 1) + 6 * value(index)
                    - 4 * value(index + 1) + value(index + 2)
                // Beyond the end the last value goes on, so more of the sum is its own there.
                let calmer = line[index] - 1.5 * bend / (index == last ? 3 : 6)
                line[index] = min(max(calmer, temperatures[index] - 0.5), temperatures[index] + 0.5)
            }
        }
        return line
    }

    /// The line itself, broken off where an hour is missing.
    var path: CGPath {
        let path = CGMutablePath()
        for piece in pieces {
            path.move(to: piece[0])
            // An hour alone is a dot.
            if piece.count == 1 { path.addLine(to: piece[0]) }
            Self.draw(piece, in: path)
        }
        return path
    }

    /// Everything between the line and `floor`.
    func ground(_ floor: CGFloat) -> CGPath {
        let path = CGMutablePath()
        for piece in pieces where piece.count > 1 {
            path.move(to: CGPoint(x: piece[0].x, y: floor))
            path.addLine(to: piece[0])
            Self.draw(piece, in: path)
            path.addLine(to: CGPoint(x: piece[piece.count - 1].x, y: floor))
            path.closeSubpath()
        }
        return path
    }

    /// The upper edge of the sheet from one round corner to the other. It goes on across a gap.
    func edge(_ width: CGFloat) -> CGPath {
        let path = CGMutablePath()
        guard let start = pieces.first?.first, let end = pieces.last?.last else { return path }
        let corner: CGFloat = 40
        path.move(to: CGPoint(x: 0, y: start.y + corner))
        path.addQuadCurve(to: CGPoint(x: min(corner, start.x), y: start.y), control: CGPoint(x: 0, y: start.y))
        for piece in pieces {
            if let from = Optional(path.currentPoint), from != piece[0] {
                let third = (piece[0].x - from.x) / 3
                path.addCurve(
                    to: piece[0], control1: CGPoint(x: from.x + third, y: from.y),
                    control2: CGPoint(x: piece[0].x - third, y: piece[0].y))
            }
            Self.draw(piece, in: path)
        }
        path.addLine(to: CGPoint(x: max(width - corner, end.x), y: end.y))
        path.addQuadCurve(to: CGPoint(x: width, y: end.y + corner), control: CGPoint(x: width, y: end.y))
        return path
    }

    /// The sheet under its edge.
    func sheet(_ size: CGSize) -> CGPath {
        let path = CGMutablePath()
        path.addPath(edge(size.width))
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: size.height))
        path.closeSubpath()
        return path
    }

    /// The height of the edge above one place, the line's own where there is one.
    func y(at x: CGFloat) -> CGFloat {
        guard let first = pieces.first?.first, let last = pieces.last?.last else { return 0 }
        if x <= first.x { return first.y }
        if x >= last.x { return last.y }
        var before = first
        for piece in pieces {
            if x < piece[0].x {
                return Self.bend(from: before.y, 0, to: piece[0].y, 0, (x - before.x) / (piece[0].x - before.x))
            }
            before = piece[piece.count - 1]
            guard x <= before.x, let next = piece.firstIndex(where: { $0.x >= x }) else { continue }
            guard next > 0 else { return piece[0].y }
            let (from, to) = (piece[next - 1], piece[next])
            let step = to.x - from.x
            return Self.bend(
                from: from.y, Self.slope(piece, next - 1) * step, to: to.y, Self.slope(piece, next) * step,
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

    /// Flat on every hill, in every valley and at both ends, so that the line never swings past an hour.
    private static func slope(_ points: [CGPoint], _ index: Int) -> CGFloat {
        guard index > 0, index < points.count - 1 else { return 0 }
        func rise(_ one: Int) -> CGFloat {
            (points[one + 1].y - points[one].y) / (points[one + 1].x - points[one].x)
        }
        let (before, after) = (rise(index - 1), rise(index))
        return before * after > 0 ? 2 * before * after / (before + after) : 0
    }

    private static func draw(_ points: [CGPoint], in path: CGMutablePath) {
        for index in points.indices.dropFirst() {
            let (from, to) = (points[index - 1], points[index])
            let third = (to.x - from.x) / 3
            path.addCurve(
                to: to, control1: CGPoint(x: from.x + third, y: from.y + slope(points, index - 1) * third),
                control2: CGPoint(x: to.x - third, y: to.y - slope(points, index) * third))
        }
    }
}
