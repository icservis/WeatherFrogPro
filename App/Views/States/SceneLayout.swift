import CoreGraphics

/// Where the rim, the frog and the sign stand on a page without weather.
struct SceneLayout: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        case waiting
        /// Without a place, or while the device is looked for.
        case start(hasFoot: Bool)
    }

    let stage: Stage
    /// `nil` when there is no good room for it.
    let sign: SignStand?

    /// Smaller than this a sign says nothing any more.
    static let leastSign: CGFloat = 100
    /// Where the rows begin under the rim, clear of the frog's hands.
    static let rowsTop: CGFloat = 62
    /// What the buttons over the foot take, with some air.
    private static let capsule: CGFloat = 93
    private static let air: CGFloat = 26
    private static let largeTextFrog: CGFloat = 230

    /// - Parameters:
    ///   - header: the measured height of the words, down from `Stage.headerTop`.
    ///   - rows: the measured height of what is on the sheet.
    init(
        _ kind: Kind, sign: SceneSign?, size: CGSize, safeTop: CGFloat, sides: PageSides = PageSides(), header: CGFloat,
        title: CGFloat = 26, rows: CGFloat = 0, hasLargeText: Bool = false
    ) {
        var stage = Stage(
            size: size, safeTop: safeTop, sides: sides, header: header, title: title, hasLargeText: hasLargeText)
        let words = stage.headerTop + header
        /// `share` and `least` are the room above and under the rim, `frog` his width.
        let (share, least, frog): (CGFloat, CGFloat, CGFloat) = switch kind {
        case .waiting: (568 / 874, max(223, Self.rowsTop + rows + Self.capsule), 340)
        case .start(hasFoot: false): (552 / 874, 246, 380)
        case .start(hasFoot: true): (552 / 874, 299, 380)
        }
        let width = hasLargeText ? Self.largeTextFrog : min(frog, size.width)
        stage.frogWidth = width
        stage.frogLeft = hasLargeText ? size.width - width - 12 : (size.width - width) / 2

        var rim = min((size.height * share).rounded(), size.height - least)
        let foot: CGFloat = switch sign {
        case .dots: 112
        case .asleep, nil: 54
        case .question: 78
        }
        let room = rim - foot - words - Self.air
        self.sign = switch sign {
        case nil: nil
        case .dots: room >= SignFigure.dots.height ? SignStand(sign: .dots, room: SignFigure.dotsCap, foot: foot) : nil
        case .asleep?, .question?:
            room >= Self.leastSign ? sign.map { SignStand(sign: $0, room: room, foot: foot) } : nil
        }
        // Nothing between the words and the frog: he looks out right under them, however many there are.
        if sign != nil, self.sign == nil { rim = words + Self.air + Stage.frogEyes * width }
        stage.lowered = rim - stage.rim
        self.stage = stage
    }
}

/// A sign and the room it has.
struct SignStand: Sendable, Hashable {
    let sign: SceneSign
    /// The most it may take, from its cap line to its foot.
    let room: CGFloat
    /// Air between its foot and the rim.
    let foot: CGFloat
}

/// The three dots, and the most room each sign takes across.
enum SignFigure {
    /// As wide as the ellipsis of the digits' font, 201 high to its cap line, of which only the foot is ink.
    static let dots = CGSize(width: 170, height: 38)
    static let dotsCap: CGFloat = 201
    /// How far the round dots reach under the line that the letters stand on.
    static let dotsSink: CGFloat = 2.5

    /// The left edge of the sign, and the most it may take from there.
    static func line(_ sign: SceneSign, width: CGFloat) -> (x: CGFloat, width: CGFloat) {
        switch sign {
        case .dots: (Stage.margin, dots.width)
        case .asleep: (Stage.margin, min(346, width - 2 * Stage.margin))
        case .question: (width / 2 - 93, min(276, width / 2 + 93 - 18))
        }
    }

    /// The letters as high as `height`, and lower where they would be wider than `width`. `nil` for the dots.
    static func figure(_ sign: SceneSign, height: CGFloat, width: CGFloat) -> TemperatureFigure? {
        let figure: TemperatureFigure
        switch sign {
        case .dots: return nil
        case .asleep: figure = TemperatureFigure(sign: "Zz", raised: "z", raisedSize: 0.58, height: height)
        case .question:
            figure = TemperatureFigure(sign: "?", raised: "°", raisedSize: TemperatureFigure.ringSize, height: height)
        }
        return figure.scaled(min(1, width / figure.width))
    }

    /// Where a sign as wide as `figure` begins, from the leading side. "?" is not mirrored, so its dot is over
    /// the frog only if it has the same place on the screen in every language.
    static func x(_ sign: SceneSign, figure: CGFloat, width: CGFloat, isMirrored: Bool) -> CGFloat {
        let x = line(sign, width: width).x
        return sign == .question && isMirrored ? width - x - figure : x
    }

    /// How bright the dots are: from 1 to 0.35 and back, 1.1 seconds each way.
    static func dotsOpacity(at time: Double) -> Double {
        0.675 + 0.325 * cos(time / 1.1 * .pi)
    }
}
