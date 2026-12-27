import CoreGraphics

/// Where the big number of a wide page stands, with high and low beside it and the frog behind whose head it ends.
///
/// The number is as high for every temperature of up to two figures. A longer one is lower, until it and high and
/// low have room.
struct WideNumber: Sendable, Equatable {
    let figure: TemperatureFigure
    /// The upper left corner of the number, and of high and low.
    let origin, range: CGPoint
    /// Beside a low number high and low are written smaller.
    let isRangeSmall: Bool
    /// The left end of the frog, whose face covers the foot of the last figure.
    var frogX: CGFloat

    /// The measured sizes of high and low.
    struct RangeSizes: Sendable, Hashable {
        var large, small: CGSize
    }

    /// The widest from 0 to 39 degrees and the one whose ring begins last, for one point of height.
    private static let widest: (width: CGFloat, ring: CGFloat) = (0...39).reduce((0, 0)) { most, value in
        let figure = TemperatureFigure("\(value)°", height: 100)
        return (max(most.0, figure.width / 100), max(most.1, figure.degree.minX / 100))
    }

    /// The part of the sky that is the number's, from under the buttons down to its foot. High and low hang beside it.
    static func room(on stage: WideStage) -> CGRect {
        let isWide = !stage.isNarrow
        let isTight = !stage.hasPlacesOpen && stage.height < 800
        let right = stage.page - (stage.hasPlacesOpen ? 92 : isWide || isTight ? 200 : 28)
        let foot = stage.rim - (stage.frogWidth * 46 / 320).rounded()
        let top: CGFloat = stage.isLow ? stage.wordsTop : stage.hasPlacesOpen || isWide || isTight ? 45 : 98
        let first = max(stage.foldBand?.upperBound ?? 0, stage.start + stage.wordsWidth + stage.wordsGap)
        return CGRect(x: first, y: top, width: right - first, height: foot - top)
    }

    /// - Parameters:
    ///   - ranges: `nil` when high and low are not known.
    ///   - words: where the words on the sky stand.
    ///   - isMirrored: the page runs from the right. The ring is on the side of the words then, so high and low
    ///     stand clear of the whole number.
    init(
        _ text: String?, on stage: WideStage, ranges: RangeSizes?, words: [CGRect], isFrost: Bool = false,
        isMirrored: Bool = false
    ) {
        let isWide = !stage.isNarrow
        let frog = stage.frogWidth
        let room = Self.room(on: stage)
        let (first, right, foot) = (room.minX, room.maxX, room.maxY)
        let end = stage.page - (isWide ? 32 : 22)
        let eyes = stage.rim - frog * Stage.frogEyes
        let most = min(room.height, (right - first) / Self.widest.width)
        let ring = isMirrored ? Self.widest.width : Self.widest.ring

        /// The number as high as it can be when it starts at `near`, and whether high and low hang free.
        func fit(_ near: CGFloat, _ range: CGSize) -> (figure: TemperatureFigure, isFree: Bool) {
            let tail = end - near - range.width
            let height = max(24, min(most, (end - first - range.width - 2) / ring))
            let full = TemperatureFigure(text, height: height)
            let digits = isMirrored ? full.width : full.digits
            let gap = isMirrored ? full.width : full.degree.minX
            let share = min(1, (right - near) / full.width, (tail - 2) / max(1, gap), (tail - 8) / digits)
            let figure = full.scaled(max(24 / height, share))
            let hung = foot - figure.height + figure.degree.height + range.height + 25 * figure.height / 188
            return (figure, hung <= eyes)
        }
        func fit(_ near: CGFloat) -> (figure: TemperatureFigure, isSmall: Bool) {
            guard let ranges else { return (fit(near, .zero).figure, false) }
            if most >= 160 {
                let large = fit(near, ranges.large)
                if large.isFree { return (large.figure, false) }
            }
            return (fit(near, ranges.small).figure, true)
        }

        var near = first
        var best = fit(near)
        let count = (text ?? "\u{2212}").filter { $0 != "°" }.count
        if count > 2 {
            // Clear of the words beside it, which a shorter one never reaches.
            let beside = words.filter { $0.maxY > foot - best.figure.height }.map(\.maxX).max() ?? 0
            if beside + 16 > near {
                near = beside + 16
                best = fit(near)
            }
        }
        let figure = best.figure
        let size = ranges.map { best.isSmall ? $0.small : $0.large } ?? .zero
        let scale = figure.height / 188

        // Where his face stands, from the left of the number: round the foot of the last figure, or beside it
        // when it is the only one.
        let last = text?.last(where: \.isNumber)
        let width = TemperatureFigure(last.map(String.init), height: figure.height).digits
        let stem: CGFloat? = count < 2 ? nil : last == "1" ? 0.154 : last == "4" ? 0.265 : nil
        let middle = figure.digits - (stem.map { width * $0 + frog * 0.03 } ?? width * (count < 2 ? 0.1 : 0.5))
        let face = (isMirrored ? figure.width - middle : middle) - frog / 2

        // Under the ring, and clear of a 4 that reaches out.
        let beside = isMirrored ? figure.width + 8 : max(figure.degree.minX + 2, figure.digits + 8)
        var x = right - figure.width
        if isWide { x = min(x, near + (x - near) * 0.55) }
        x = max(min(x, near), x - max(0, x + face - (stage.page - stage.frogEdge - frog)))
        x -= max(0, x + beside + size.width - end)

        self.figure = figure
        isRangeSmall = best.isSmall
        origin = CGPoint(x: x, y: foot - figure.height)
        let underRing = foot - figure.height + (isMirrored ? 0 : figure.degree.height)
        let hanging = foot - figure.height + (isFrost ? 78 : 88) * scale
        range = CGPoint(x: x + beside, y: max(underRing, min(hanging, eyes - size.height - 10 * scale)))
        frogX = stage.frog(at: x + face, beside: words)
    }
}

/// Keeps the last number, so that its outlines are built once and not on every body call. Nothing observes it.
@MainActor
final class WideNumberCache {
    private struct Request: Equatable {
        var text: String?
        var stage: WideStage
        var ranges: WideNumber.RangeSizes?
        var words: [CGRect]
        var isFrost, isMirrored: Bool
    }

    private var last: (request: Request, number: WideNumber)?

    func number(
        _ text: String?, on stage: WideStage, ranges: WideNumber.RangeSizes?, words: [CGRect], isFrost: Bool,
        isMirrored: Bool
    ) -> WideNumber {
        let request = Request(
            text: text, stage: stage, ranges: ranges, words: words, isFrost: isFrost, isMirrored: isMirrored)
        if let last, last.request == request { return last.number }
        let number = WideNumber(
            text, on: stage, ranges: ranges, words: words, isFrost: isFrost, isMirrored: isMirrored)
        last = (request, number)
        return number
    }
}
