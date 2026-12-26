import SwiftUI

/// The sign in the strokes of the number, behind the frog.
struct SceneSignView: View {
    let stand: SignStand
    let stage: Stage
    let palette: Palette
    let isResting: Bool

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let motion = Motion(stage: stage)
        let (size, picture) = draw(in: SignFigure.line(stand.sign, width: stage.size.width).width)
        let x = SignFigure.x(
            stand.sign, figure: size.width, width: stage.size.width, isMirrored: layoutDirection == .rightToLeft)
        picture
            .accessibilityHidden(true)
            .follows { [foot = stand.foot] scrolled in
                Pose(x: x, y: motion.rim(scrolled) - foot - size.height, opacity: motion.words(scrolled))
            }
    }

    private func draw(in width: CGFloat) -> (size: CGSize, some View) {
        let figure = figure(in: width)
        let size = figure.map { CGSize(width: $0.width, height: $0.height) }
            ?? CGSize(width: SignFigure.dots.width, height: stand.room)
        return (size, ZStack(alignment: .topLeading) {
            if let figure {
                TemperatureFigureView(figure: figure, palette: palette, stage: stage)
            } else {
                Dots(height: stand.room, palette: palette, isResting: isResting)
            }
        })
    }

    private func figure(in width: CGFloat) -> TemperatureFigure? {
        let figure: TemperatureFigure
        switch stand.sign {
        case .dots: return nil
        case .asleep: figure = TemperatureFigure(sign: "Zz", raised: "z", raisedSize: 0.58, height: stand.room)
        case .question:
            figure = TemperatureFigure(
                sign: "?", raised: "°", raisedSize: TemperatureFigure.ringSize, height: stand.room)
        }
        return figure.scaled(min(1, width / figure.width))
    }
}

/// They stand on the foot of a number as high as `height`, whose light falls on them.
private struct Dots: View {
    let height: CGFloat
    let palette: Palette
    let isResting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isStill = isResting || reduceMotion
        // By the clock, so that the dots a page leaves to the next one do not start again.
        TimelineView(.animation(minimumInterval: 1 / 30, paused: isStill)) { context in
            FigurePaint(path: Self.path(foot: height), scale: height / Stage.figureHeight, palette: palette)
                .frame(width: SignFigure.dots.width, height: height)
                .opacity(
                    isStill ? 1 : SignFigure.dotsOpacity(at: context.date.timeIntervalSinceReferenceDate))
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private static func path(foot: CGFloat) -> Path {
        let size = SignFigure.dots, dot: CGFloat = 39
        return Path { path in
            for number in 0..<3 {
                path.addEllipse(in: CGRect(
                    x: CGFloat(number) * (size.width - dot) / 2, y: foot + SignFigure.dotsSink - size.height,
                    width: dot, height: size.height))
            }
        }
    }
}
