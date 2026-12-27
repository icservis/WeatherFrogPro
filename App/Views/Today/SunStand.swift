import CoreGraphics

/// Where the sun or the moon stands on the line, and the word for now beside it: clear of the edges, of the times of
/// sunrise and sunset, of the line and of each other.
struct SunStand: Sendable, Hashable {
    let isUp: Bool
    let center: CGPoint
    /// The middle of the word.
    let word: CGPoint

    /// The ball and the strong part of its shine.
    static let sun: CGFloat = 20
    static let moon: CGFloat = 13
    /// Room for the word in every language.
    static let wordSize = CGSize(width: 32, height: 16)
    /// The words under the ground begin so far below it.
    static let names: CGFloat = 10

    /// - Parameters:
    ///   - share: how far into the day it is.
    ///   - times: from the left edge of the time of sunrise to the right edge of that of sunset, when they stand under
    ///     the ground.
    init(arc: SunArc, width: CGFloat, share: CGFloat, times: ClosedRange<CGFloat>?) {
        isUp = arc.height(at: share) < arc.horizon - 2
        let radius = isUp ? Self.sun : Self.moon
        let half = Self.wordSize.width / 2
        // Around midnight a little beside its time, or the edge of the page would cut it.
        let room = min(radius + 2, width / 2)...max(width - radius - 2, width / 2)
        let words = min(half + 4, width / 2)...max(width - half - 4, width / 2)
        func inside(_ x: CGFloat, _ range: ClosedRange<CGFloat>) -> CGFloat {
            min(max(x, range.lowerBound), range.upperBound)
        }
        /// Down to the right is more than 0.
        func slope(_ x: CGFloat) -> CGFloat {
            (arc.height(at: inside(x + 16, 0...width) / width) - arc.height(at: inside(x - 16, 0...width) / width)) / 32
        }

        /// Over this height, and over the line where that is higher.
        func over(_ foot: CGFloat, at x: CGFloat) -> CGPoint {
            let line = stride(from: x - half - 2, through: x + half + 2, by: 4)
                .map { arc.height(at: inside($0, 0...width) / width) - 2 }
                .min() ?? foot
            return CGPoint(x: x, y: min(foot, line) - 3 - Self.wordSize.height / 2)
        }

        var x = inside(share * width, room)
        guard !isUp else {
            let y = min(arc.height(at: x / width), arc.horizon)
            center = CGPoint(x: x, y: y)
            // Over the sun and a little off the hill, or in the hill where the page's title is close.
            let isOver = y - radius - 4 - Self.wordSize.height > -6
            let aside = inside(slope(x) * 9, -11...11) * (isOver ? 1 : -1)
            let way = radius + 4 + Self.wordSize.height / 2
            // Not across the ground either, which is close on a day of a few hours.
            let isAcross = abs(y + way - arc.horizon) < Self.wordSize.height / 2 + 3
            if isAcross, !isOver, times != nil {
                // Nor among the times under it: beside the sun, outside the hill.
                let beside = radius + 4 + half
                word = CGPoint(x: inside(x + (slope(x) > 0 ? beside : -beside), words), y: y)
                return
            }
            let under = isAcross ? arc.horizon + Self.wordSize.height / 2 + 3 : y + way
            word = CGPoint(x: inside(x + aside, words), y: isOver ? y - way : under)
            return
        }

        // Its shine does not lie under the letters.
        let clearance = radius + 6
        if let times, times.lowerBound - clearance < x, x < times.upperBound + clearance {
            let beside = x < (times.lowerBound + times.upperBound) / 2
                ? times.lowerBound - clearance : times.upperBound + clearance
            guard room.contains(beside) else {
                // In a night of an hour or two there is no room beside the times: the moon stands on the ground.
                center = CGPoint(x: x, y: arc.horizon - radius - 1)
                word = over(center.y - radius, at: inside(x, words))
                return
            }
            x = beside
        }
        let y = max(arc.height(at: x / width), arc.horizon)
        center = CGPoint(x: x, y: y)
        // The line runs down past the moon: the word steps aside from it.
        let under = CGPoint(
            x: inside(x - inside(slope(x) * 9, -11...11), words), y: y + radius + 3 + Self.wordSize.height / 2)
        guard let times else {
            word = under
            return
        }
        let isLeft = x < times.lowerBound
        let gap = isLeft ? times.lowerBound - under.x : under.x - times.upperBound
        // Read together with a time close to it the word would belong to that. Over the ground it stands alone.
        guard gap < half + 8 else {
            word = under
            return
        }
        let clear = isLeft ? times.lowerBound - half - 8 : times.upperBound + half + 8
        word = over(min(y - radius, arc.horizon), at: inside(clear, words))
    }

    /// Whether a sign as wide as this has room on the ground at `x`.
    func leavesRoom(at x: CGFloat, on ground: CGFloat, width: CGFloat) -> Bool {
        let isClearOfWord = word.y > ground || abs(word.x - x) > (Self.wordSize.width + width) / 2
        return isClearOfWord && abs(center.x - x) > (isUp ? Self.sun : Self.moon) + width / 2
    }
}
