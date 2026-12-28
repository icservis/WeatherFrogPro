import SwiftUI
import WeatherFrogKit

/// What the moving chart is drawn from. Worked out when the forecast or the window changes, never for an hour.
struct HourSheet: Hashable {
    let stage: HourStage
    let layout: GraphLayout
    let names: HourNames
    let palette: Palette

    var road: HourRoad { stage.road }

    /// Of the buttons on the sky: it is deep at every hour, so they are those of the dark appearance.
    var overSky: Palette {
        Palette(layout.sky.backdrop, isDark: true, hasIncreasedContrast: palette.outline != nil)
    }

    func spot(_ hour: Int) -> GraphLayout.Spot? { layout.spots.first { $0.slot == hour } }

    /// Whether the line of the reading goes through a word.
    func isCrossed(_ frame: CGRect, at hour: Int) -> Bool {
        hour > 0 && abs(stage.graph.x(Double(hour)) - frame.midX) < frame.width / 2 + 5
    }

    /// A frame in the window, turned round for who reads from the right.
    func inWindow(_ frame: CGRect) -> CGRect {
        guard layout.isMirrored else { return frame }
        return CGRect(x: stage.window.width - frame.maxX, y: frame.minY, width: frame.width, height: frame.height)
    }
}

/// Everything that lies in the scroll view and moves with the hours, or against them to stay where it is.
struct HourStrip: View {
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        let hand = sheet.stage.graph.first
        HourPicture(sheet: sheet).equatable()
        HourHalo(sheet: sheet, hour: hour)
        HourCurve(sheet: sheet).equatable()
        if sheet.stage.graph.frogWidth > 0 {
            GraphFrog(
                layout: sheet.layout, palette: sheet.palette, isResting: CGFloat(hour) * sheet.road.step > hand)
        }
        HourWords(sheet: sheet, hour: hour)
        HourLine(sheet: sheet, hour: hour)
        ForEach(sheet.names.days) { HourDayName(day: $0, sheet: sheet, hour: hour) }
    }
}

/// Everything under the line. It does not change with the hour, so it is drawn once. It goes on beyond the hours at
/// both ends, for a finger can pull them.
private struct HourPicture: View, Equatable {
    let sheet: HourSheet

    nonisolated static func == (one: HourPicture, other: HourPicture) -> Bool { one.sheet == other.sheet }

    var body: some View {
        let (layout, stage) = (sheet.layout, sheet.stage)
        let size = layout.stage.size
        ZStack(alignment: .topLeading) {
            GraphSky(layout: layout, hours: stage)
            // Nothing in it is fine enough for more than one pixel to a point.
            LinePicture(layout: layout, palette: sheet.palette, scale: 1) { $0.glow(in: $1) }
            canvas { paint, context in paint.paper(in: context) }
            LinePicture(
                layout: layout, palette: sheet.palette, scale: 2, foot: layout.stage.hours, isEndless: true
            ) { $0.ground(in: $1) }
            canvas { paint, context in
                guard stage.graph.kind != .side else { return }
                paint.nights(in: context)
                paint.bars(in: context)
            }
            if stage.graph.kind == .side {
                // They end before the readout, which stands at the left of them.
                HourRows(road: sheet.road, height: size.height) {
                    canvas { paint, context in paint.nights(in: context) }
                } mask: {
                    RowMask(stage: stage, isMirrored: layout.isMirrored, softer: 80)
                }
                HourRows(road: sheet.road, height: size.height) {
                    canvas { paint, context in paint.bars(in: context) }
                } mask: {
                    RowMask(stage: stage, isMirrored: layout.isMirrored)
                }
            }
            canvas { paint, context in paint.edge(in: context) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func canvas(_ draw: @escaping (SheetPaint, GraphicsContext) -> Void) -> some View {
        Canvas { [sheet] context, size in
            var context = context
            let stage = sheet.layout.stage
            context.translateBy(x: stage.reach, y: 0)
            context.mirror(sheet.layout)
            let whole = CGSize(width: stage.size.width, height: size.height)
            draw(SheetPaint(layout: sheet.layout, palette: sheet.palette, size: whole), context)
        }
        // The readout's sheet covers the rest.
        .frame(
            width: sheet.layout.stage.whole.width,
            height: sheet.stage.shelf.map { $0 + Stage.corner } ?? sheet.layout.stage.size.height)
        .padding(.horizontal, -sheet.layout.stage.reach)
    }
}

/// The line and the weather over it, before the light of the hour that is read.
private struct HourCurve: View, Equatable {
    let sheet: HourSheet

    nonisolated static func == (one: HourCurve, other: HourCurve) -> Bool { one.sheet == other.sheet }

    var body: some View {
        let layout = sheet.layout
        ZStack(alignment: .topLeading) {
            LinePicture(layout: layout, palette: sheet.palette) { $0.line(in: $1) }
            GraphSymbols(
                layout: layout, palette: sheet.palette, housed: sheet.stage.isBesideClock ? sheet.stage : nil)
        }
        .frame(width: layout.stage.size.width, height: layout.stage.size.height, alignment: .topLeading)
    }
}

private struct HourHalo: View {
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        let (graph, line) = (sheet.stage.graph, sheet.layout.line)
        LineHalo(light: sheet.layout.sky.rim(Double(hour)).color)
            .animation(.linear(duration: 0.15), value: hour)
            .staysAtHour(sheet.road) { line.y(at: graph.x(Double($0))) }
    }
}

private struct RowMask: View {
    let stage: HourStage
    let isMirrored: Bool
    /// So much longer what is broad takes to come in, or its corner would be seen.
    var softer: CGFloat = 0

    var body: some View {
        let (from, to) = (stage.readout.y - 34 - softer / 2, stage.readout.y - 4)
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: stage.rowsBegin.lowerBound / stage.window.width),
                    .init(color: .black, location: (stage.rowsBegin.upperBound + softer) / stage.window.width),
                ],
                startPoint: isMirrored ? .trailing : .leading, endPoint: isMirrored ? .leading : .trailing)
            LinearGradient(
                stops: [
                    .init(color: .black, location: from / stage.window.height),
                    .init(color: .clear, location: to / stage.window.height),
                ],
                startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: Words on the hours

private struct HourWords: View {
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        let (layout, palette) = (sheet.layout, sheet.palette)
        // The readout on its side ends where the first hour begins.
        let glass = sheet.stage.glass.leading
        let edge = sheet.stage.graph.kind == .side ? sheet.stage.graph.first - 13 : glass
        ForEach(layout.figures, id: \.frame.minX) { word($0, from: glass, palette.ink) }
        ForEach(layout.hours, id: \.frame.minX) { label in
            word(label, from: edge, label == layout.hours.first ? palette.ink : palette.ink2)
        }
        ForEach(layout.sums, id: \.frame.minX) { word($0, from: edge, palette.blue) }
        ForEach(layout.winds, id: \.label.frame.minX) { wind in
            WindWord(wind: wind, sheet: sheet, isCrossed: sheet.isCrossed(wind.frame, at: hour), edge: edge)
        }
    }

    private func word(_ label: GraphLayout.Label, from edge: CGFloat, _ color: LinearColor) -> some View {
        Text(verbatim: label.text)
            .font(label.font.font)
            .tracking(label.font.tracking)
            .foregroundStyle(Color(color))
            .fixedSize()
            .modifier(HourWord(
                frame: label.frame, sheet: sheet, isCrossed: sheet.isCrossed(label.frame, at: hour), edge: edge))
    }
}

extension GraphLayout.WindMark {
    /// Of the number and its arrow.
    fileprivate var frame: CGRect {
        let left = turn == nil ? label.frame.minX : arrow.x - GraphLayout.arrow / 2
        return CGRect(x: left, y: label.frame.minY, width: label.frame.maxX - left, height: label.frame.height)
    }
}

/// It takes no hour, so of all the words only the two that change are made again.
private struct WindWord: View {
    let wind: GraphLayout.WindMark
    let sheet: HourSheet
    let isCrossed: Bool
    let edge: CGFloat

    var body: some View {
        HStack(spacing: 3) {
            if let turn = wind.turn {
                Image(systemName: "arrow.up")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(sheet.palette.ink2))
                    .rotationEffect(.degrees(turn))
                    .frame(width: GraphLayout.arrow)
            }
            Text(verbatim: wind.label.text).font(wind.label.font.font).foregroundStyle(Color(sheet.palette.ink))
        }
        .fixedSize()
        .modifier(HourWord(frame: wind.frame, sheet: sheet, isCrossed: isCrossed, edge: edge))
    }
}

/// Puts a word at its place, whole or not there. Under the line of the reading it steps aside; the readout has it.
private struct HourWord: ViewModifier {
    let frame: CGRect
    let sheet: HourSheet
    let isCrossed: Bool
    /// Nothing of it is seen before this in the window.
    let edge: CGFloat

    func body(content: Content) -> some View {
        let (stage, road) = (sheet.stage, sheet.road)
        let place = sheet.layout.frame(frame)
        let end = stage.glass.trailing
        let (leading, trailing) = road.isMirrored ? (end, edge) : (edge, end)
        if let seen = road.seen(from: place.minX, to: place.maxX, leading: leading, trailing: trailing) {
            content
                .opacity(isCrossed ? 0 : 1)
                .animation(.linear(duration: 0.15), value: isCrossed)
                .frame(width: frame.width, height: frame.height)
                .isSeen(seen, on: road)
                .offset(x: place.minX, y: place.minY)
        }
    }
}

// MARK: The line of the reading

/// From the curve down to the wind, or behind the readout's sheet, with its dot. At the first hour there is only the
/// dot, whose light lies behind the curve.
private struct HourLine: View {
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        let (graph, road) = (sheet.stage.graph, sheet.road)
        let height: @Sendable (CGFloat) -> CGFloat = { [line = sheet.layout.line] in line.y(at: graph.x(Double($0))) }
        // The line is drawn as long as it can be.
        let longest = sheet.stage.readingEnd(at: -Stage.corner - sheet.stage.window.width)
        let spot = sheet.spot(hour)
        let color = spot.map { TemperatureScale.color(celsius: $0.hour.temperature) } ?? sheet.palette.ink2
        LineBeam(color: color, palette: sheet.palette, height: longest)
            .animation(.linear(duration: 0.15), value: hour)
            .visualEffect { [stage = sheet.stage] line, space in
                let offset = space.bounds(of: .scrollView)?.minX ?? 0
                let hour = road.place(at: offset)
                let (top, x) = (height(hour), road.x(of: hour) - offset)
                let foot = stage.readingEnd(at: road.isMirrored ? stage.window.width - x : x)
                return line
                    .scaleEffect(x: 1, y: max(foot - top, 0) / longest, anchor: .top)
                    .opacity(Double(min(hour * 2, 1)))
                    .offset(x: x + offset - space.size.width / 2, y: top)
            }
        LineDot(color: color, palette: sheet.palette, light: sheet.layout.sky.rim(Double(hour)).color)
            .animation(.linear(duration: 0.15), value: hour)
            .staysAtHour(road, height: height)
    }
}

// MARK: What stands still over the hours

/// Stands over the light hours of its day and stays in view as long as they do.
private struct HourDayName: View {
    let day: HourNames.Day
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        if day.seen != nil {
            let (road, view) = (sheet.road, sheet.names.view)
            let label = day.label
            let ink = day.inks[road.held(hour)]
            InkedWord(ink: ink) {
                Text(verbatim: label.text).font(label.font.font).tracking(label.font.tracking).fixedSize()
            }
            .frame(width: day.width, height: label.frame.height)
            .visualEffect { [day] name, space in
                let offset = space.bounds(of: .scrollView)?.minX ?? 0
                let stand = day.stand(at: offset, on: road, in: view)
                return name.offset(x: offset + stand.x, y: label.frame.minY).opacity(stand.share)
            }
        }
    }
}

/// Some words in the ink of the hour, with its shade behind them where they need one.
struct InkedWord<Words: View>: View {
    let ink: HourNames.Ink
    @ViewBuilder let words: Words

    var body: some View {
        words
            .foregroundStyle(Color(ink.color))
            .background {
                RoundedRectangle(cornerRadius: 20)
                    .fill(Color(ink.shade?.color ?? ink.color))
                    .padding(.horizontal, -18)
                    .padding(.vertical, -8)
                    .blur(radius: 9)
                    .opacity(ink.shade?.share ?? 0)
            }
            .animation(.linear(duration: 0.2), value: ink)
    }
}
