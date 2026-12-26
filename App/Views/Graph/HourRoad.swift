import CoreGraphics

/// The place of every hour in the content, and of the content in the window.
///
/// Moving through all of the content reads all of the hours: the line of the reading wanders from the first
/// hour's place at one end to the last hour's at the other. Hours are counted from the first one, a missing one
/// counted too.
struct HourRoad: Sendable, Hashable {
    /// The first hour in the content.
    let first: CGFloat
    let hourWidth: CGFloat
    let window: CGFloat
    /// The width of everything that moves.
    let content: CGFloat
    /// The last hour. With all of three days it is the 71st after the first.
    let last: Int
    /// Laid out for who reads from the right: the first hour stands there.
    let isMirrored: Bool

    /// A finger's way for an hour is never less, however few the hours are.
    static let leastStep: CGFloat = 8

    /// - Parameters:
    ///   - after: the room behind the last hour.
    ///   - last: the last hour, counted from the first.
    init(
        first: CGFloat, hourWidth: CGFloat, after: CGFloat, window: CGFloat, last: Int, isMirrored: Bool = false
    ) {
        self.first = first
        self.hourWidth = hourWidth
        self.window = window
        self.last = max(last, 0)
        self.isMirrored = isMirrored
        let drawn = (first + CGFloat(self.last) * hourWidth + after).rounded()
        content = max(drawn, window + CGFloat(self.last) * Self.leastStep)
    }

    /// How far the content can be moved, and how far for one hour.
    var range: CGFloat { content - window }
    var step: CGFloat { last > 0 ? range / CGFloat(last) : 0 }

    /// The hour that is read, with its fraction on the way to the next.
    func hour(at offset: CGFloat) -> CGFloat {
        guard step > 0 else { return 0 }
        return min(max(pulledHour(at: offset), 0), CGFloat(last))
    }

    /// The same, going on beyond both ends when a finger pulls the hours further.
    func pulledHour(at offset: CGFloat) -> CGFloat {
        step > 0 ? (isMirrored ? range - offset : offset) / step : 0
    }

    /// The nearest hour there is.
    func held(_ hour: Int) -> Int { min(max(hour, 0), last) }

    func offset(of hour: Int) -> CGFloat {
        // In this order the last hour is exactly at the end.
        let way = last > 0 ? range * CGFloat(held(hour)) / CGFloat(last) : 0
        return isMirrored ? range - way : way
    }

    /// The hour drawn at a place of the content.
    func hour(under x: CGFloat) -> Int {
        guard hourWidth > 0 else { return 0 }
        return Int(min(max(((isMirrored ? content - x : x) - first) / hourWidth, 0), CGFloat(last)).rounded())
    }

    /// Where an hour is drawn in the content.
    func x(of hour: CGFloat) -> CGFloat {
        let x = first + hour * hourWidth
        return isMirrored ? content - x : x
    }

    /// The hour whose place the dot takes. Close to a whole hour it is that one, for a scroll view rests on
    /// whole pixels only.
    func place(at offset: CGFloat) -> CGFloat {
        let hour = hour(at: offset)
        return abs(hour - hour.rounded()) * step < 1.2 ? hour.rounded() : hour
    }

    /// The first and the last hour at which something from `left` to `right` in the content is wholly inside the
    /// window. They can lie beyond both ends, as far as the hours could be pulled with it still whole. `nil` when
    /// it is so at none of the hours there are.
    func seen(from left: CGFloat, to right: CGFloat, leading: CGFloat = 5, trailing: CGFloat = 5) -> ClosedRange<Int>? {
        guard step > 0 else { return left >= leading && right <= window - trailing ? 0...0 : nil }
        let (low, high) = (right - window + trailing, left - leading)
        guard low <= high else { return nil }
        // A hair's breadth of rounding does not hide a word.
        let from = ((isMirrored ? range - high : low) / step - 0.001).rounded(.up)
        let to = ((isMirrored ? range - low : high) / step + 0.001).rounded(.down)
        return from <= to && from <= CGFloat(last) && to >= 0 ? Int(from)...Int(to) : nil
    }

    /// How visible a word is that is whole from the first to the last hour of `seen`: it comes and goes between
    /// two hours, so at rest it is all there or not at all.
    func share(of seen: ClosedRange<Int>, at offset: CGFloat) -> Double {
        share(of: seen, atHour: pulledHour(at: offset))
    }

    func share(of seen: ClosedRange<Int>, atHour hour: CGFloat) -> Double {
        let comes = (hour - CGFloat(seen.lowerBound) + 0.8) / 0.6
        let goes = (CGFloat(seen.upperBound) + 0.8 - hour) / 0.6
        return Double(min(max(comes, 0), 1) * min(max(goes, 0), 1))
    }
}
