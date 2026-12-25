import SwiftUI

/// The number in its light: a gradient, a hair-thin lit edge and one soft shadow. Drawn once,
/// afterwards only moved. What it says is up to the page, because an outline cannot be read out.
struct TemperatureFigureView: View {
    let figure: TemperatureFigure
    let palette: Palette
    let stage: Stage

    var body: some View {
        let motion = Motion(stage: stage)
        ZStack(alignment: .topLeading) {
            draw(figure.outline)
            draw(figure.ring)
                .follows(isNested: true) { [left = figure.degree.minX] in motion.ring(left: left, $0) }
        }
        .frame(width: figure.width, height: figure.height, alignment: .topLeading)
        // Digits run from left to right in every language.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func draw(_ path: Path) -> some View {
        FigurePaint(path: path, scale: figure.height / Stage.figureHeight, palette: palette)
    }
}

/// The light on a number of any size. `scale` is its height over that of the full one.
struct FigurePaint: View {
    let path: Path
    let scale: CGFloat
    let palette: Palette

    var body: some View {
        let stops = zip(palette.figure, Palette.figureStops).map { Gradient.Stop(color: Color($0), location: $1) }
        Outline(path: path)
            .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                .shadow(.inner(color: .white.opacity(0.7), radius: 0.4 * scale, y: scale))
                .shadow(.drop(color: Color(palette.shade).opacity(0.24), radius: 16 * scale, y: 10 * scale)))
    }
}

private struct Outline: Shape {
    let path: Path

    func path(in rect: CGRect) -> Path { path }
}
