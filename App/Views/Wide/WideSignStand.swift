import CoreGraphics

/// Where the sign of a wide page without weather stands: in the number's place, over the frog. He keeps his own
/// whatever the sign is, so from one to the next only the sign changes.
struct WideSignStand: Sendable, Equatable {
    /// The upper left corner, and the size from the cap line to the foot.
    let origin: CGPoint
    let size: CGSize
    /// `nil` for the dots.
    let figure: TemperatureFigure?

    /// How far each foot is over the rim, and how wide the frog under it, on a phone. The dots begin at his hand.
    private static let dots: (foot: CGFloat, frog: CGFloat, x: CGFloat) = (112, 340, -3)
    private static let question: (foot: CGFloat, frog: CGFloat) = (78, 380)
    /// The middle of the dot of "?", as a share of the figure's width with its ring.
    static let questionDot: CGFloat = 0.327

    /// - Parameter isMirrored: the page runs from the right. "?" does not, so its dot is on its other side then.
    init(_ sign: SceneSign, on stage: WideStage, frogX: CGFloat, isMirrored: Bool = false) {
        let frog = stage.frogWidth, middle = frogX + frog / 2
        guard sign != .dots else {
            let scale = frog / Self.dots.frog
            let room = Self.rooms(on: stage)[0]
            figure = nil
            size = CGSize(width: SignFigure.dots.width * scale, height: SignFigure.dotsCap * scale)
            origin = CGPoint(
                x: max(room.minX, min(frogX + Self.dots.x * scale, room.maxX - size.width)),
                y: stage.rim - Self.dots.foot * scale - size.height)
            return
        }
        let isQuestion = sign == .question
        let own = SignFigure.figure(sign, height: 100, width: .infinity)
        let shape = (own?.width ?? 100) / 100
        // What is over the middle of him: the dot of "?", or the middle of the sign.
        let dot = isQuestion ? isMirrored ? 1 - Self.questionDot : Self.questionDot : 0.5
        let foot = isQuestion ? stage.rim - frog * Self.question.foot / Self.question.frog
            : WideNumber.room(on: stage).maxY
        /// The largest that has room, and where it begins, not farther from its place than `slack`.
        func largest(slack: CGFloat) -> (height: CGFloat, x: CGFloat) {
            Self.rooms(on: stage).map { room in
                let height = min(
                    foot - room.minY, room.width / shape, (middle + slack - room.minX) / (dot * shape),
                    (room.maxX - middle + slack) / ((1 - dot) * shape))
                let width = height * shape
                return (height, max(room.minX, min(middle - dot * width, room.maxX - width)))
            }
            .max { $0.height < $1.height } ?? (0, 0)
        }
        // The dot leaves the middle only where the sign would be too small.
        var best = largest(slack: isQuestion ? 0 : .infinity)
        if best.height < SceneLayout.leastSign { best = largest(slack: isQuestion ? 0.08 * frog : .infinity) }
        figure = own?.scaled(best.height / 100)
        size = CGSize(width: best.height * shape, height: best.height)
        origin = CGPoint(x: best.x, y: foot - best.height)
    }

    /// Beside the buttons, as the number, and under them. Clear of the words, that go up to the end of their column
    /// more often than those about the weather.
    private static func rooms(on stage: WideStage) -> [CGRect] {
        let number = WideNumber.room(on: stage)
        let first = max(number.minX, stage.margin + stage.wordsWidth + 22)
        let top = max(number.minY, stage.capsuleTop + stage.capsuleHeight + 10)
        return [
            CGRect(x: first, y: number.minY, width: number.maxX - first, height: number.maxY - number.minY),
            CGRect(x: first, y: top, width: stage.page - stage.margin - first, height: number.maxY - top),
        ]
    }
}
