import SwiftUI
import WeatherFrogKit

/// The sky, the sheet under it and everything written on both. Nothing here changes while an hour is read.
struct GraphChart: View {
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        let stage = layout.stage
        ZStack(alignment: .topLeading) {
            GraphSky(layout: layout)
            GraphSheet(layout: layout, palette: palette)
            if stage.frogWidth > 0 {
                GraphFrog(layout: layout, palette: palette)
            }
            GraphSymbols(layout: layout, palette: palette)
        }
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }
}

struct GraphSymbols: View {
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        ForEach(layout.symbols) { symbol in
            WeatherSymbol(name: symbol.name, palette: colors(symbol))
                // As large as it was drawn, at every size of the text.
                .font(.system(size: 19.5))
                .position(x: layout.x(symbol.center.x), y: symbol.center.y)
        }
    }

    /// The symbols stand on the sky of their hour, not on paper.
    private func colors(_ symbol: GraphLayout.Symbol) -> Palette {
        let isHot = layout.sky.backdrop == .heat
        var palette = palette
        let night = LinearColor(hex: 0xb4c3dc)
        // In winter the sky can be light before the sun is up, and then has the colour of a cloud at night.
        palette.cloud = symbol.isDaylight || contrast(night, symbol) < 1.5
            ? LinearColor(hex: isHot ? 0x7893ad : 0xffffff) : night
        // More contrast is asked for, which a light cloud does not have on a light sky.
        let dark = LinearColor(hex: 0x2c4a66)
        if palette.outline != nil, contrast(palette.cloud, symbol) < min(3, contrast(dark, symbol)) {
            palette.cloud = dark
        }
        palette.drop = LinearColor(
            hex: symbol.isDaylight && layout.sky.backdrop != .rain && !palette.isDark ? 0x0f6fd0 : 0x9bd4ff)
        palette.sun = LinearColor(hex: isHot ? palette.isDark ? 0xc94a00 : 0xf58200 : 0xffb800)
        palette.moon = LinearColor(hex: 0xdfe5ff)
        palette.star = palette.moon
        return palette
    }

    /// The least contrast of a colour with the sky anywhere behind a symbol.
    private func contrast(_ color: LinearColor, _ symbol: GraphLayout.Symbol) -> Double {
        let stage = layout.stage
        return [-12, 0, 12].map { side in
            color.contrast(
                layout.sky.light(stage.slot(symbol.center.x + side), down: stage.skyShare(symbol.center.y)))
        }.min() ?? 1
    }
}

struct GraphSky: View {
    let layout: GraphLayout
    /// The stage of moving hours.
    var hours: HourStage?

    var body: some View {
        let marks = SkyMarks(layout, hours: hours)
        ZStack(alignment: .topLeading) {
            if let picture = layout.sky.picture(layout.stage) {
                Image(decorative: picture, scale: 1)
                    .interpolation(.high)
                    .scaleEffect(x: layout.isMirrored ? -1 : 1)
            }
            Canvas { context, _ in
                var context = context
                context.mirror(layout)
                for dot in marks.dots {
                    let edge = 2 * dot.radius
                    let frame = CGRect(
                        x: dot.center.x - dot.radius, y: dot.center.y - dot.radius, width: edge, height: edge)
                    context.fill(Path(ellipseIn: frame), with: .color(.white.opacity(dot.light)))
                }
                let water = Color(.sRGB, red: 235 / 255, green: 248 / 255, blue: 248 / 255)
                for drop in marks.drops {
                    context.stroke(
                        Path { $0.move(to: drop.from); $0.addLine(to: drop.to) },
                        with: .linearGradient(
                            Gradient(colors: [water.opacity(0), water.opacity(drop.light)]),
                            startPoint: drop.from, endPoint: drop.to),
                        style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                }
            }
        }
        .frame(width: layout.stage.size.width, height: layout.stage.skyHeight, alignment: .topLeading)
        .modifier(SkyFade(layout: layout))
    }
}

/// Beside open places the chart's sky comes out of the window's, and its rain and stars with it: what falls there on
/// the page behind goes as they come, so that it is never twice as much.
private struct SkyFade: ViewModifier {
    let layout: GraphLayout

    func body(content: Content) -> some View {
        let stage = layout.stage
        if stage.fade > 0 {
            content.mask {
                LinearGradient(
                    colors: [.clear, .black], startPoint: UnitPoint(x: layout.x(0) / stage.size.width, y: 0),
                    endPoint: UnitPoint(x: layout.x(stage.fade) / stage.size.width, y: 0))
            }
        } else {
            content
        }
    }
}

private struct GraphSheet: View {
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        Canvas { context, size in
            var context = context
            context.mirror(layout)
            let paint = SheetPaint(layout: layout, palette: palette, size: size)
            paint.paper(in: context)
            paint.nights(in: context)
            paint.ground(in: context)
            paint.edge(in: context)
            paint.bars(in: context)
            paint.line(in: context)
            if let first = layout.spots.first { GraphDot.draw(first, palette: palette, in: context) }
        }
    }
}

/// The parts of the sheet, for a canvas that is mirrored already.
struct SheetPaint {
    let layout: GraphLayout
    let palette: Palette
    let size: CGSize

    private var stage: GraphStage { layout.stage }

    func paper(in context: GraphicsContext) {
        context.fill(
            Path(layout.line.sheet(size)),
            with: .linearGradient(
                Gradient(colors: [Color(palette.lit), Color(palette.paper)]),
                startPoint: CGPoint(x: 0, y: stage.top - 8), endPoint: CGPoint(x: 0, y: stage.paper)))
    }

    /// - Parameter foot: where the shade begins to fade out. Without it the shade goes on to the lower edge.
    func nights(in context: GraphicsContext, foot: CGFloat? = nil) {
        let ink = Color(palette.ink).opacity(palette.isDark ? 0.055 : 0.045)
        let shade = foot.map { foot in
            GraphicsContext.Shading.linearGradient(
                Gradient(colors: [ink, ink.opacity(0)]), startPoint: CGPoint(x: 0, y: foot),
                endPoint: CGPoint(x: 0, y: foot + HourStage.nightFade))
        } ?? .color(ink)
        context.drawLayer { context in
            context.clip(to: Path(layout.line.sheet(size)))
            for night in layout.nights {
                let frame = CGRect(
                    x: night.lowerBound, y: 0, width: night.upperBound - night.lowerBound, height: size.height)
                context.fill(Path(frame), with: shade)
            }
        }
    }

    func ground(in context: GraphicsContext) {
        context.drawLayer { ground($0, size, colors) }
    }

    /// The light along the edge of the sheet.
    func edge(in context: GraphicsContext) {
        let edge = Path(layout.line.edge(size.width))
        context.stroke(edge, with: .color(.white.opacity(palette.isDark ? 0.28 : 0.75)), lineWidth: 1.2)
        if let outline = palette.outline { context.stroke(edge, with: .color(Color(outline)), lineWidth: 1.5) }
    }

    func bars(in context: GraphicsContext) {
        let rain = Color(palette.rain)
        for bar in layout.bars {
            context.fill(
                Path(roundedRect: bar, cornerRadius: stage.isMoving ? min(3.4, bar.width / 2) : bar.width * 0.45),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: rain.opacity(0.45), location: 0), .init(color: rain, location: 0.5),
                        .init(color: rain, location: 1),
                    ]),
                    startPoint: CGPoint(x: 0, y: stage.rain),
                    endPoint: CGPoint(x: 0, y: stage.rain + stage.rainRoom)))
        }
    }

    func line(in context: GraphicsContext) {
        context.stroke(
            Path(layout.line.path), with: colors, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
    }

    /// The colour of every hour at its place.
    private var colors: GraphicsContext.Shading {
        let stops = layout.spots.map { spot in
            Gradient.Stop(
                color: Color(TemperatureScale.color(celsius: spot.hour.temperature)),
                location: Double(spot.slot) / Double(GraphStage.hourCount - 1))
        }
        return .linearGradient(
            Gradient(stops: stops), startPoint: CGPoint(x: stage.first, y: 0), endPoint: CGPoint(x: stage.last, y: 0))
    }

    /// The colours go on under the line and fade out before the labels and towards both ends.
    private func ground(_ layer: GraphicsContext, _ size: CGSize, _ colors: GraphicsContext.Shading) {
        var layer = layer
        layer.fill(Path(layout.line.ground(stage.hours)), with: colors)
        layer.blendMode = .destinationIn
        let strength = palette.isDark ? 0.5 : 0.46
        layer.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [.black.opacity(strength), .black.opacity(0)]),
                startPoint: CGPoint(x: 0, y: stage.top - 6), endPoint: CGPoint(x: 0, y: stage.hours)))
        layer.blendMode = .destinationOut
        func fade(_ from: CGFloat, _ to: CGFloat, _ frame: CGRect) {
            layer.fill(
                Path(frame),
                with: .linearGradient(
                    Gradient(colors: [.black, .black.opacity(0)]), startPoint: CGPoint(x: from, y: 0),
                    endPoint: CGPoint(x: to, y: 0)))
        }
        fade(
            stage.first - 10, stage.first + 40, CGRect(x: 0, y: 0, width: stage.first + 40, height: size.height))
        // Where the line itself ends, which with fewer hours is before the edge.
        let end = layout.spots.last?.point.x ?? stage.last
        fade(end, end - 30, CGRect(x: end - 30, y: 0, width: size.width - end + 30, height: size.height))
    }
}

extension GraphicsContext {
    /// Turns round what a page draws that reads from the right. Not with `scaleEffect` on the canvas: while it is
    /// scrolled a canvas draws only the part in view, and round an effect it takes the wrong one for it.
    mutating func mirror(_ layout: GraphLayout) {
        guard layout.isMirrored else { return }
        translateBy(x: layout.stage.size.width, y: 0)
        scaleBy(x: -1, y: 1)
    }
}

/// The dot on the line at one hour.
enum GraphDot {
    static func draw(_ spot: GraphLayout.Spot, palette: Palette, in context: GraphicsContext) {
        let circle = Path(
            ellipseIn: CGRect(x: spot.point.x - 8.5, y: spot.point.y - 8.5, width: 17, height: 17))
        context.fill(circle, with: .color(Color(TemperatureScale.color(celsius: spot.hour.temperature))))
        context.stroke(circle, with: .color(Color(palette.paper)), lineWidth: 4)
    }
}

/// He holds the shelf before the first hour. His light comes from the same side however the page runs.
struct GraphFrog: View {
    let layout: GraphLayout
    let palette: Palette
    /// The hours have taken him away.
    var isResting = false

    @Environment(\.isChartFrogAway) private var isAway

    var body: some View {
        let stage = layout.stage
        let scale = stage.frogWidth / Stage.frogPicture.width
        let edge = layout.spots.first?.point.y ?? stage.top
        let shelf = layout.frame(CGRect(x: 0, y: edge, width: stage.first, height: 80))
        let frog = layout.frame(
            CGRect(origin: CGPoint(x: stage.margin, y: edge - stage.frogChin), size: stage.frogSize))
        ZStack(alignment: .topLeading) {
            // Only on the sheet.
            EdgeFrogShadow(isAwake: true, size: Stage.frogPicture, palette: palette)
                .scaleEffect(scale, anchor: .topLeading)
                .offset(
                    x: frog.minX - shelf.minX + 9 * stage.frogWidth / 320,
                    y: 10 * stage.frogWidth / 320 - stage.frogChin)
                .frame(width: shelf.width, height: shelf.height, alignment: .topLeading)
                .clipped()
                .offset(x: shelf.minX, y: shelf.minY)
            LivingFrog(mood: FrogMood(layout.sky.backdrop), isResting: isResting, size: stage.frogSize)
                .offset(x: frog.minX, y: frog.minY)
        }
        .opacity(isAway ? 0 : 1)
        .animation(.easeOut(duration: 0.2), value: isAway)
    }
}

extension EnvironmentValues {
    /// A sheet over the chart has the frog.
    @Entry var isChartFrogAway = false
}

/// The words, and the line that reads one hour. Labels it would cross step aside; the readout has them.
struct GraphWords: View {
    let layout: GraphLayout
    let palette: Palette
    let selected: GraphLayout.Spot?

    var body: some View {
        Canvas { context, _ in
            let ink = Color(palette.ink)
            let heading = layout.stage.kind == .stacked ? [] : [layout.title, layout.note].compactMap(\.self)
            for name in layout.days + heading {
                if let shade = name.shade { draw(shade, behind: name.label, in: context) }
                draw(name.label, Color(name.ink), in: context)
            }
            for figure in layout.figures where !isCrossed(figure) { draw(figure, ink, in: context) }
            // The first one stays as drawn, unless large text reaches far over the hours after it.
            let isFirstKept = layout.stage.kind != .stacked
            for (index, hour) in layout.hours.enumerated() where index == 0 && isFirstKept || !isCrossed(hour) {
                draw(hour, Color(index == 0 ? palette.ink : palette.ink2), in: context)
            }
            for sum in layout.sums where !isCrossed(sum) { draw(sum, Color(palette.blue), in: context) }
            for wind in layout.winds {
                draw(wind.label, ink, in: context)
                guard let turn = wind.turn else { continue }
                var context = context
                context.translateBy(x: layout.x(wind.arrow.x), y: wind.arrow.y)
                context.rotate(by: .degrees(turn))
                let arrow = Text(Image(systemName: "arrow.up")).font(.system(size: 10, weight: .semibold))
                context.draw(arrow.foregroundStyle(Color(palette.ink2)), at: .zero)
            }
            if let selected { drawLine(selected, in: context) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func isCrossed(_ label: GraphLayout.Label) -> Bool {
        selected.map { GraphLayout.crosses($0.point.x, label) } ?? false
    }

    /// A soft cloud behind the letters, without an edge that could be seen.
    private func draw(_ shade: GraphLayout.Shade, behind label: GraphLayout.Label, in context: GraphicsContext) {
        var context = context
        context.addFilter(.blur(radius: 8))
        let frame = layout.frame(label.frame).insetBy(dx: -14, dy: -6)
        context.fill(
            Path(roundedRect: frame, cornerRadius: frame.height / 2),
            with: .color((shade.isWhite ? Color.white : .black).opacity(shade.share)))
    }

    private func draw(_ label: GraphLayout.Label, _ color: Color, in context: GraphicsContext) {
        let text = context.resolve(
            Text(verbatim: label.text).font(label.font.font).tracking(label.font.tracking).foregroundStyle(color))
        let frame = layout.frame(label.frame)
        let size = text.measure(in: CGSize(width: CGFloat.infinity, height: .infinity))
        // Only the name of a place can be longer than its room.
        guard size.width > frame.width + 1 else {
            context.draw(text, at: CGPoint(x: frame.midX, y: frame.midY))
            return
        }
        let scale = max(frame.width / size.width, 0.7)
        var context = context
        context.translateBy(x: frame.minX, y: frame.midY)
        context.scaleBy(x: scale, y: scale)
        context.draw(
            text, in: CGRect(x: 0, y: -size.height / 2, width: frame.width / scale + 1, height: size.height))
    }

    private func drawLine(_ spot: GraphLayout.Spot, in context: GraphicsContext) {
        var context = context
        context.mirror(layout)
        let foot = layout.stage.wind - 4
        context.stroke(
            Path { $0.move(to: spot.point); $0.addLine(to: CGPoint(x: spot.point.x, y: foot)) },
            with: .color(Color(palette.ink).opacity(0.5)), lineWidth: 1.5)
        GraphDot.draw(spot, palette: palette, in: context)
    }
}
