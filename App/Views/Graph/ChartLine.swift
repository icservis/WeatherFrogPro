import SwiftUI
import WeatherFrogKit

// MARK: What is painted

/// The line is the bright rim of a hill with the light behind it. Its colour lies under the rim, and in the ground more
/// hills stand one before the other.
extension SheetPaint {
    var colors: LineColors { LineColors(layout: layout) }

    /// - Parameter change: what is made of a colour at an hour, and how much of it there is.
    func shading(_ change: (LinearColor, Double) -> (color: LinearColor, share: Double)) -> GraphicsContext.Shading {
        // Every half hour one.
        let (colors, count) = (colors, (GraphStage.hourCount - 1) * 2)
        let stops = (0...count).map { step in
            let slot = Double(step) / 2
            let (color, share) = change(colors.color(slot), slot)
            return Gradient.Stop(color: Color(color).opacity(share), location: Double(step) / Double(count))
        }
        return .linearGradient(
            Gradient(stops: stops), startPoint: CGPoint(x: stage.first, y: 0), endPoint: CGPoint(x: stage.last, y: 0))
    }

    /// Soft without a blur: strokes over each other, each a little narrower and stronger than the one before.
    private func soft(
        _ path: Path, _ widths: ClosedRange<CGFloat>, with shading: GraphicsContext.Shading,
        in context: GraphicsContext
    ) {
        var context = context
        let count = Int((widths.upperBound - widths.lowerBound) / 2)
        for step in 0..<count {
            let part = Double(step + 1) / Double(count)
            let width = widths.upperBound - (widths.upperBound - widths.lowerBound) * CGFloat(part)
            context.opacity = part * part
            context.stroke(path, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }

    /// Behind the sheet, which covers all of it that is not sky.
    func glow(in context: GraphicsContext) {
        let light = shading { _, slot in
            let rim = layout.sky.rim(slot)
            return (rim.color, rim.share * (palette.isDark ? 0.07 : 0.1))
        }
        context.drawLayer { context in
            soft(Path(layout.line.path), 4...56, with: light, in: context)
            fadeOut(layout.line.gaps, in: context)
        }
    }

    func line(in context: GraphicsContext) {
        context.drawLayer { context in
            cord(in: context)
            fadeOut(layout.line.gaps + layout.line.ends, in: context)
        }
        if stage.isMoving { rest(in: context) }
    }

    /// Takes away what is drawn in some places, softly at both ends of each.
    func fadeOut(_ places: [ClosedRange<CGFloat>], in layer: GraphicsContext) {
        var layer = layer
        layer.blendMode = .destinationOut
        for place in places {
            let width = place.upperBound - place.lowerBound
            let soft = min(GraphLine.fade / width, 0.5)
            layer.fill(
                Path(CGRect(x: place.lowerBound, y: 0, width: width, height: size.height)),
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .black.opacity(0), location: 0), .init(color: .black, location: soft),
                        .init(color: .black, location: 1 - soft), .init(color: .black.opacity(0), location: 1),
                    ]),
                    startPoint: CGPoint(x: place.lowerBound, y: 0), endPoint: CGPoint(x: place.upperBound, y: 0)))
        }
    }

    private func cord(in context: GraphicsContext) {
        let path = Path(layout.line.path)
        context.drawLayer { context in
            context.clip(to: Path(layout.line.sheet(size, reach: stage.reach)))
            // The slope in the light, and its colour under it.
            soft(path, 4...30, with: shading { color, _ in (color, 0.16) }, in: context)
            func body(_ width: CGFloat, _ change: (LinearColor) -> LinearColor) {
                context.stroke(
                    path, with: shading { color, _ in (change(color), 1) },
                    style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            if palette.isDark {
                body(9) { $0.mixed(.black, 0.08) }
            } else {
                // By day sky and paper are as light as the rim. There the colour is broader, with a deep lower edge.
                for step in 0...2 {
                    body(15 - 2 * CGFloat(step)) {
                        $0.deepened(on: palette.lit).mixed($0.mixed(.black, 0.08), Double(step) / 2)
                    }
                }
            }
        }
        context.stroke(
            path, with: shading { _, slot in (layout.sky.rim(slot).color.mixed(.white, 0.45), 1) },
            style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
    }

    /// How far the end of the line takes to run out.
    static let restLength: CGFloat = 54

    /// After the last hour it runs out in a few dots: here the forecast ends.
    private func rest(in context: GraphicsContext) {
        guard let last = layout.spots.last else { return }
        let own = colors.color(Double(last.slot))
        let color = Color(palette.isDark ? own : own.deepened(on: palette.lit))
        for step in 0..<4 {
            let part = CGFloat(step) / 3
            let size = 5.5 - 2 * part
            let center = CGPoint(x: last.point.x + 19 + 10 * CGFloat(step), y: last.point.y)
            context.fill(
                Path(ellipseIn: CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)),
                with: .color(color.opacity(1 - 0.7 * part)))
        }
    }

    /// Lower hills before the first, each calmer and further in the mist of the paper. Beyond the hours, where all is
    /// level, they would be stripes: there the mist gets thicker evenly.
    func hills(in layer: GraphicsContext) {
        let (line, room, whole) = (layout.line, stage.hours - stage.top, stage.whole)
        let heights = layout.spots.map(\.point.y)
        let mean = heights.reduce(0, +) / CGFloat(max(heights.count, 1))
        guard let first = layout.spots.first?.point, let last = layout.spots.last?.point else { return }
        var mist = layer
        mist.blendMode = .destinationOut
        func far(_ y: CGFloat, _ depth: CGFloat) -> CGFloat {
            mean + (y - mean) * (1 - 0.17 * depth) + room * (0.05 + 0.115 * depth)
        }
        let (thin, soft) = (0.27, Self.level / (last.x - first.x + 2 * Self.level))
        let across = Gradient(stops: [
            .init(color: .black.opacity(0), location: 0), .init(color: .black.opacity(thin), location: soft),
            .init(color: .black.opacity(thin), location: 1 - soft), .init(color: .black.opacity(0), location: 1),
        ])
        for hill in 1...3 {
            let (depth, reach) = (CGFloat(hill), CGFloat(hill) * 26)
            var path = Path()
            path.move(to: CGPoint(x: whole.minX, y: size.height))
            for x in stride(from: whole.minX, through: whole.maxX + 6, by: 6) {
                let beside = (-3...3).map { (part: Int) -> CGFloat in
                    line.y(at: x + CGFloat(part) * reach / 3 - depth * 17)
                }
                let near = beside.reduce(0, +) / 7
                path.addLine(to: CGPoint(x: x, y: far(near, depth)))
            }
            path.addLine(to: CGPoint(x: whole.maxX, y: size.height))
            path.closeSubpath()
            mist.fill(
                path,
                with: .linearGradient(
                    across, startPoint: CGPoint(x: first.x - Self.level, y: 0),
                    endPoint: CGPoint(x: last.x + Self.level, y: 0)))
        }
        for (end, edge) in [(first, whole.minX), (last, whole.maxX)] {
            let outside = end.x + (edge < end.x ? -Self.level : Self.level)
            mist.drawLayer { context in
                context.fill(
                    Path(CGRect(
                        x: min(end.x, edge), y: 0, width: abs(end.x - edge), height: size.height)),
                    with: .linearGradient(
                        Gradient(colors: [.black.opacity(0), .black.opacity(1 - pow(1 - thin, 3))]),
                        startPoint: CGPoint(x: 0, y: far(end.y, 0.5)), endPoint: CGPoint(x: 0, y: far(end.y, 3.5))))
                context.blendMode = .destinationIn
                context.fill(
                    Path(whole),
                    with: .linearGradient(
                        Gradient(colors: [.black.opacity(0), .black]), startPoint: CGPoint(x: end.x, y: 0),
                        endPoint: CGPoint(x: outside, y: 0)))
            }
        }
    }

    /// So far beyond the hours the hills are gone.
    private static let level: CGFloat = 36
}

// MARK: Pictures

/// A part of the moving sheet as a picture of its own. A canvas in a scroll view can be drawn again for every part that
/// comes into view, and the line has too many layers for that.
struct LinePicture: View {
    let layout: GraphLayout
    let palette: Palette
    /// Pixels for a point, or those of the screen.
    var scale: CGFloat?
    /// Where it ends, if that is not a little under the line.
    var foot: CGFloat?
    /// It goes on beyond both ends, level.
    var isEndless = false
    let draw: (SheetPaint, GraphicsContext) -> Void

    @Environment(\.displayScale) private var displayScale
    /// What the line's own light and shadow need over and under it, and beside it.
    private static let air: CGFloat = 40

    var body: some View {
        let frame = frame
        if frame.height > 0, let picture = picture(frame) {
            let whole = layout.frame(layout.stage.whole)
            LevelPicture(
                image: picture, scale: scale ?? displayScale,
                before: isEndless ? frame.minX - whole.minX : 0, after: isEndless ? whole.maxX - frame.maxX : 0)
                .offset(x: isEndless ? whole.minX : frame.minX, y: frame.minY)
                .frame(width: layout.stage.size.width, height: layout.stage.size.height, alignment: .topLeading)
        }
    }

    /// In whole points, so that nothing shows where a stretched end begins.
    private var frame: CGRect {
        let stage = layout.stage
        let heights = layout.spots.map(\.point.y)
        let top = max((heights.min() ?? 0) - Self.air, 0)
        let left = max(stage.first - Self.air, stage.whole.minX)
        let end = (layout.spots.last?.point.x ?? stage.last) + SheetPaint.restLength + Self.air
        return layout.frame(CGRect(
            x: left, y: top, width: min(end, stage.whole.maxX) - left,
            height: min(foot ?? (heights.max() ?? 0) + Self.air, stage.size.height) - top)).integral
    }

    private func picture(_ frame: CGRect) -> CGImage? {
        let renderer = ImageRenderer(
            content: Canvas { [layout, palette, draw] context, _ in
                var context = context
                context.translateBy(x: -frame.minX, y: -frame.minY)
                context.mirror(layout)
                draw(SheetPaint(layout: layout, palette: palette, size: layout.stage.size), context)
            }
            .frame(width: frame.width, height: frame.height))
        renderer.scale = scale ?? displayScale
        return renderer.cgImage
    }
}

/// A picture whose first and last column go on to both sides. Where the hours can be pulled beyond their ends all is
/// level, and needs no picture of its own.
struct LevelPicture: View {
    let image: CGImage
    let scale: CGFloat
    var before: CGFloat = 0
    var after: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            end(0, before)
            Image(decorative: image, scale: scale).interpolation(.high)
            end(image.width - 1, after)
        }
    }

    @ViewBuilder private func end(_ column: Int, _ width: CGFloat) -> some View {
        if width > 0, let edge = image.cropping(to: CGRect(x: column, y: 0, width: 1, height: image.height)) {
            Image(decorative: edge, scale: scale)
                .resizable()
                .interpolation(.none)
                .frame(width: width, height: CGFloat(image.height) / scale)
        }
    }
}

// MARK: The hour that is read

/// The mark on the line.
struct LineDot: View {
    let color: LinearColor
    let palette: Palette
    /// Behind the hill at this hour.
    let light: LinearColor

    static let size: CGFloat = 19

    var body: some View {
        ZStack {
            Circle().fill(Color(light.mixed(.white, 0.7)))
            Circle().strokeBorder(Color(color), lineWidth: 3)
            if !palette.isDark {
                Circle().strokeBorder(Color(color.deepened(on: palette.lit)), lineWidth: 1)
            }
        }
        .frame(width: Self.size, height: Self.size)
    }
}

/// The light of the mark, behind the line, or it would wash out its colour. Made of a gradient, so that it can be moved
/// without being drawn again.
struct LineHalo: View {
    /// Behind the hill at this hour.
    let light: LinearColor

    static let size: CGFloat = 60

    /// As bright at every hour: the light of the day is lighter than that of the moon, so there is less of it.
    var body: some View {
        let share = min(0.36 / light.luminance, 0.75)
        return Circle()
            .fill(RadialGradient(
                stops: (0...6).map { step in
                    let way = Double(step) / 6
                    return .init(color: Color(light).opacity(share * pow(1 - way, 2) * (1 + 2 * way)), location: way)
                },
                center: .center, startRadius: 0, endRadius: Self.size / 2))
            .frame(width: Self.size, height: Self.size)
    }
}

/// From the mark down through the rows: the light of the hour falls on them.
struct LineBeam: View {
    let color: LinearColor
    let palette: Palette
    let height: CGFloat

    static let width: CGFloat = 34

    var body: some View {
        let hour = Color(color.mixed(palette.isDark ? .white : .black, 0.12))
        ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(
                    colors: [Color(color).opacity(palette.isDark ? 0.42 : 0.38), Color(color).opacity(0)],
                    startPoint: .top, endPoint: .bottom))
                .mask {
                    LinearGradient(
                        stops: (0...8).map { step in
                            let side = abs(Double(step) - 4) / 4
                            return .init(color: .black.opacity(pow(1 - side, 1.6)), location: Double(step) / 8)
                        },
                        startPoint: .leading, endPoint: .trailing)
                }
            Capsule()
                .fill(LinearGradient(
                    stops: [
                        .init(color: hour, location: 0), .init(color: hour.opacity(0.85), location: 0.35),
                        .init(color: hour.opacity(0.18), location: 0.93), .init(color: hour.opacity(0), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom))
                .frame(width: 2)
        }
        .frame(width: Self.width, height: max(height, 0))
    }
}
