import SwiftUI
import WeatherFrogKit

/// The sky and the sheet under it, up to the line. Nothing here changes while an hour is read.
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
        }
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The line and the weather over it, before the light of the hour that is read. Drawn once.
private struct GraphCurve: View, Equatable {
    let layout: GraphLayout
    let palette: Palette

    nonisolated static func == (one: GraphCurve, other: GraphCurve) -> Bool {
        one.layout == other.layout && one.palette == other.palette
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                var context = context
                context.mirror(layout)
                SheetPaint(layout: layout, palette: palette, size: size).line(in: context)
            }
            GraphSymbols(layout: layout, palette: palette)
        }
    }
}

struct GraphSymbols: View {
    let layout: GraphLayout
    let palette: Palette
    /// Of a chart that is moved, where the system keeps a side of the window for its clock.
    var housed: HourStage?

    var body: some View {
        ForEach(layout.symbols) { symbol in
            let colors = colors(symbol), shade = shade(behind: colors.cloud, symbol)
            WeatherSymbol(name: symbol.name, palette: colors)
                // As large as it was drawn, at every size of the text.
                .font(.system(size: 19.5))
                // Close around it and softer farther out, so that no edge can be seen.
                .shadow(color: Color(Self.dark).opacity(min(1, shade * 2)), radius: 2)
                .shadow(color: Color(Self.dark).opacity(shade), radius: 5)
                .position(x: layout.x(symbol.center.x), y: symbol.center.y)
                .modifier(BesideClock(middle: layout.x(symbol.center.x), stage: housed))
        }
    }

    /// Whole or not there, like the words of the hours, so that none is cut by the clock.
    private struct BesideClock: ViewModifier {
        let middle: CGFloat
        let stage: HourStage?

        func body(content: Content) -> some View {
            if let stage {
                let road = stage.road
                // On the side without it they go out of the window.
                let (first, last) = (stage.glass.leading, stage.glass.trailing)
                let (from, to) = (first > 40 ? first : -20, last > 40 ? last : -20)
                let (leading, trailing) = road.isMirrored ? (to, from) : (from, to)
                if let seen = road.seen(
                    from: middle - 13, to: middle + 13, leading: leading, trailing: trailing) {
                    content.isSeen(seen, on: road)
                }
            } else {
                content
            }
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
        if palette.outline != nil, contrast(palette.cloud, symbol) < min(3, contrast(Self.dark, symbol)) {
            palette.cloud = Self.dark
        }
        let (deep, pale) = (LinearColor(hex: 0x0f6fd0), LinearColor(hex: 0x9bd4ff))
        palette.drop = contrast(deep, symbol) > contrast(pale, symbol) ? deep : pale
        palette.sun = LinearColor(hex: isHot ? palette.isDark ? 0xfff4d0 : 0xf58200 : 0xffb800)
        palette.moon = LinearColor(hex: 0xdfe5ff)
        palette.star = palette.moon
        return palette
    }

    private static let dark = LinearColor(hex: 0x2c4a66)

    /// How much of a dark shade a white cloud needs around it on a pale sky to be told from it. The sun alone has its
    /// colour for that.
    private func shade(behind cloud: LinearColor, _ symbol: GraphLayout.Symbol) -> Double {
        guard cloud.luminance > 0.5, !symbol.name.hasPrefix("sun.max") else { return 0 }
        let sky = skies(behind: symbol).max { $0.luminance < $1.luminance } ?? .black
        return stride(from: 0, to: 0.9, by: 0.05).first {
            cloud.contrast(sky.covered(by: Self.dark, $0)) >= 3
        } ?? 0.9
    }

    /// The least contrast of a colour with the sky anywhere behind a symbol.
    private func contrast(_ color: LinearColor, _ symbol: GraphLayout.Symbol) -> Double {
        skies(behind: symbol).map(color.contrast).min() ?? 1
    }

    private func skies(behind symbol: GraphLayout.Symbol) -> [LinearColor] {
        let stage = layout.stage
        return [-12, 0, 12].map {
            layout.sky.light(stage.slot(symbol.center.x + $0), down: stage.skyShare(symbol.center.y))
        }
    }
}

struct GraphSky: View {
    let layout: GraphLayout
    /// The stage of moving hours.
    var hours: HourStage?

    var body: some View {
        let reach = layout.stage.reach
        ZStack(alignment: .topLeading) {
            HourColors(sky: layout.sky, stage: layout.stage)
                .scaleEffect(x: layout.isMirrored ? -1 : 1)
            let marks = SkyMarks(layout, hours: hours)
            SkyMarksView(marks: marks)
                .offset(x: reach + marks.frame.minX)
                .frame(width: layout.stage.whole.width, alignment: .topLeading)
                .scaleEffect(x: layout.isMirrored ? -1 : 1)
        }
        .frame(width: layout.stage.whole.width, height: layout.stage.skyHeight, alignment: .topLeading)
        .padding(.horizontal, -reach)
        .modifier(SkyFade(layout: layout))
    }
}

/// The colours of the sky, painted away from the main thread: a large window has two million points of it. A quarter of
/// them is enough for so soft a sky, and until they are there still fewer stand in, which nobody can tell from them.
private struct HourColors: View {
    let sky: HourSky
    let stage: GraphStage

    @State private var painted: (picture: SkyPicture, image: CGImage)?

    var body: some View {
        let picture = SkyPicture(name: "hour colours \(sky.hashValue) \(stage.hashValue)") { sky.picture(stage, step: 2) }
        let image = SkyStock.shared.ready(picture) ?? painted.flatMap { $0.picture == picture ? $0.image : nil }
        ZStack(alignment: .topLeading) {
            if let image {
                LevelPicture(image: image, scale: 0.5, before: stage.reach)
            } else if let image = sky.picture(stage, step: 4) {
                LevelPicture(image: image, scale: 0.25, before: stage.reach)
            }
        }
        // A pixel more than the sky needs must not move it where it is turned round.
        .frame(width: stage.whole.width, alignment: .topLeading)
        .task(id: picture) {
            guard image == nil, let image = await SkyStock.shared.imageAtRest(picture), !Task.isCancelled else { return }
            painted = (picture, image)
        }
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
            paint.glow(in: context)
            paint.paper(in: context)
            paint.nights(in: context)
            paint.ground(in: context)
            paint.edge(in: context)
            paint.bars(in: context)
        }
    }
}

/// The parts of the sheet, for a canvas that is mirrored already.
struct SheetPaint {
    let layout: GraphLayout
    let palette: Palette
    let size: CGSize

    var stage: GraphStage { layout.stage }

    func paper(in context: GraphicsContext) {
        context.fill(
            Path(layout.line.sheet(size, reach: stage.reach)),
            with: .linearGradient(
                Gradient(colors: [Color(palette.lit), Color(palette.paper)]),
                startPoint: CGPoint(x: 0, y: stage.top - 8), endPoint: CGPoint(x: 0, y: stage.paper)))
    }

    /// The night on the ground, as deep at every hour as in the sky over it.
    func nights(in context: GraphicsContext) {
        let (sky, whole) = (layout.sky, stage.whole)
        guard sky.hasNight else { return }
        // Darker than the day by lamplight too, where the ink is light.
        let (ink, most) = palette.isDark ? (Color.black, 0.24) : (Color(palette.ink), 0.045)
        let count = Int((whole.width / stage.hourWidth * 2).rounded(.up))
        let stops = (0...count).map { step in
            let part = Double(step) / Double(count)
            let shade = sky.shade(stage.slot(whole.minX + CGFloat(part) * whole.width))
            return Gradient.Stop(color: ink.opacity(shade * most), location: part)
        }
        context.drawLayer { context in
            context.fill(
                Path(layout.line.sheet(size, reach: stage.reach)),
                with: .linearGradient(
                    Gradient(stops: stops), startPoint: CGPoint(x: whole.minX, y: 0),
                    endPoint: CGPoint(x: whole.maxX, y: 0)))
            guard stage.kind == .stacked else { return }
            // Here the page goes on under the chart.
            context.blendMode = .destinationOut
            context.fill(
                Path(CGRect(x: whole.minX, y: size.height - 40, width: whole.width, height: 40)),
                with: .linearGradient(
                    Gradient(colors: [.black.opacity(0), .black]), startPoint: CGPoint(x: 0, y: size.height - 40),
                    endPoint: CGPoint(x: 0, y: size.height)))
        }
    }

    func ground(in context: GraphicsContext) {
        context.drawLayer { ground($0, size, shading { color, _ in (color, 1) }) }
    }

    /// The light along the edge of the sheet.
    func edge(in context: GraphicsContext) {
        let edge = Path(layout.line.edge(size.width, reach: stage.reach))
        let light = Color.white.opacity(palette.isDark ? 0.28 : 0.75)
        // Beyond moving hours it runs out together with the line.
        let end = stage.isMoving ? layout.spots.last?.point.x ?? stage.last : stage.whole.maxX
        context.stroke(
            edge,
            with: .linearGradient(
                Gradient(colors: [light, light.opacity(0)]), startPoint: CGPoint(x: end, y: 0),
                endPoint: CGPoint(x: end + Self.restLength, y: 0)),
            lineWidth: 1.2)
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
        for hour in layout.dryHours {
            context.fill(
                Path(ellipseIn: CGRect(x: hour.x - 1.75, y: hour.y, width: 3.5, height: 3.5)),
                with: .color(rain.opacity(0.55)))
        }
    }

    /// The colours go on under the line and fade out before the labels and towards both ends.
    private func ground(_ layer: GraphicsContext, _ size: CGSize, _ colors: GraphicsContext.Shading) {
        var layer = layer
        layer.fill(Path(layout.line.ground(stage.hours, reach: stage.reach)), with: colors)
        layer.blendMode = .destinationIn
        let strength = palette.isDark ? 0.5 : 0.46
        layer.fill(
            Path(stage.whole),
            with: .linearGradient(
                Gradient(colors: [.black.opacity(strength), .black.opacity(0)]),
                startPoint: CGPoint(x: 0, y: stage.top - 6), endPoint: CGPoint(x: 0, y: stage.hours)))
        hills(in: layer)
        fadeOut(layout.line.gaps, in: layer)
        layer.blendMode = .destinationOut
        func fade(_ from: CGFloat, _ to: CGFloat, _ frame: CGRect) {
            layer.fill(
                Path(frame),
                with: .linearGradient(
                    Gradient(colors: [.black, .black.opacity(0)]), startPoint: CGPoint(x: from, y: 0),
                    endPoint: CGPoint(x: to, y: 0)))
        }
        let (whole, isLevel) = (stage.whole, stage.isMoving && stage.kind != .side)
        // Hours that move have one ground up to the edge of the window and beyond.
        if !isLevel {
            fade(
                stage.first, stage.first + 50,
                CGRect(x: whole.minX, y: 0, width: stage.first + 50 - whole.minX, height: size.height))
        }
        // Where the line itself ends, which with fewer hours is before the edge.
        let end = layout.spots.last?.point.x ?? stage.last
        if stage.isMoving {
            // With the dots in which the line runs out, to a breath of colour that goes on.
            let frame = CGRect(x: end - 10, y: 0, width: whole.maxX - end + 10, height: size.height)
            layer.fill(
                Path(frame),
                with: .linearGradient(
                    Gradient(colors: [.black.opacity(0), .black.opacity(0.6)]), startPoint: CGPoint(x: end - 10, y: 0),
                    endPoint: CGPoint(x: end + Self.restLength, y: 0)))
        } else {
            fade(end, end - 30, CGRect(x: end - 30, y: 0, width: whole.maxX - end + 30, height: size.height))
        }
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

/// The mark on the line at one hour.
struct GraphDot: View {
    let spot: GraphLayout.Spot
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        LineDot(
            color: TemperatureScale.color(celsius: spot.hour.temperature), palette: palette,
            light: layout.sky.rim(Double(spot.slot)).color)
            .offset(x: layout.x(spot.point.x) - LineDot.size / 2, y: spot.point.y - LineDot.size / 2)
    }
}

private struct GraphHalo: View {
    let spot: GraphLayout.Spot
    let layout: GraphLayout

    var body: some View {
        LineHalo(light: layout.sky.rim(Double(spot.slot)).color)
            .offset(x: layout.x(spot.point.x) - LineHalo.size / 2, y: spot.point.y - LineHalo.size / 2)
    }
}

private struct GraphBeam: View {
    let spot: GraphLayout.Spot
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        LineBeam(
            color: TemperatureScale.color(celsius: spot.hour.temperature), palette: palette,
            height: layout.stage.wind - 4 - spot.point.y)
            .offset(x: layout.x(spot.point.x) - LineBeam.width / 2, y: spot.point.y)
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

/// The curve, the words, and the line that reads one hour. Labels it would cross step aside; the readout has them.
struct GraphWords: View {
    let layout: GraphLayout
    let palette: Palette
    let selected: GraphLayout.Spot?

    /// At the first hour there is only the dot: its word is always written.
    private var crossing: GraphLayout.Spot? { selected.flatMap { $0.slot > 0 ? $0 : nil } }

    var body: some View {
        let dots = [layout.spots.first, crossing].compactMap(\.self)
        ZStack(alignment: .topLeading) {
            ForEach(dots) { GraphHalo(spot: $0, layout: layout) }
            GraphCurve(layout: layout, palette: palette).equatable()
            if let crossing { GraphBeam(spot: crossing, layout: layout, palette: palette) }
            words
            ForEach(dots) { GraphDot(spot: $0, layout: layout, palette: palette) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var words: some View {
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
        }
    }

    private func isCrossed(_ label: GraphLayout.Label) -> Bool {
        crossing.map { GraphLayout.crosses($0.point.x, label) } ?? false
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
}
