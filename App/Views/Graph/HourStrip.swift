import SwiftUI
import WeatherFrogKit

/// What the moving chart is drawn from. Worked out when the forecast or the window changes, never for an hour.
struct HourSheet: Hashable {
    let stage: HourStage
    let layout: GraphLayout
    let names: HourNames
    let palette: Palette

    var road: HourRoad { stage.road }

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
        if sheet.stage.graph.frogWidth > 0 {
            GraphFrog(
                layout: sheet.layout, palette: sheet.palette, isResting: CGFloat(hour) * sheet.road.step > hand)
        }
        HourWords(sheet: sheet, hour: hour)
        HourLine(sheet: sheet, hour: hour)
        if sheet.stage.melt != nil { HourHead(sheet: sheet, hour: hour) }
        ForEach(sheet.names.days) { HourDayName(day: $0, sheet: sheet, hour: hour) }
    }
}

/// The sky, the sheet and the line. It does not take the hour, so it is drawn once.
private struct HourPicture: View, Equatable {
    let sheet: HourSheet

    nonisolated static func == (one: HourPicture, other: HourPicture) -> Bool { one.sheet == other.sheet }

    var body: some View {
        let (layout, stage) = (sheet.layout, sheet.stage)
        let size = layout.stage.size
        ZStack(alignment: .topLeading) {
            GraphSky(layout: layout, hours: stage)
            canvas { paint, context in
                paint.paper(in: context)
                paint.ground(in: context)
                guard stage.graph.kind != .side else { return }
                paint.nights(in: context, foot: stage.isUpright ? stage.graph.wind + 20 : nil)
                paint.bars(in: context)
            }
            if stage.graph.kind == .side {
                // They end before the readout, which stands at the left of them.
                HourRows(road: sheet.road, height: size.height) {
                    canvas { paint, context in
                        paint.nights(in: context)
                        paint.bars(in: context)
                    }
                } mask: {
                    RowMask(stage: stage, isMirrored: layout.isMirrored)
                }
            }
            canvas { paint, context in
                paint.edge(in: context)
                paint.line(in: context)
            }
            GraphSymbols(layout: layout, palette: sheet.palette)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    private func canvas(_ draw: @escaping (SheetPaint, GraphicsContext) -> Void) -> some View {
        Canvas { [sheet] context, size in
            var context = context
            context.mirror(sheet.layout)
            draw(SheetPaint(layout: sheet.layout, palette: sheet.palette, size: size), context)
        }
    }
}

private struct RowMask: View {
    let stage: HourStage
    let isMirrored: Bool

    var body: some View {
        let (from, to) = (stage.readout.y - 34, stage.readout.y - 4)
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: stage.rowsBegin.lowerBound / stage.window.width),
                    .init(color: .black, location: stage.rowsBegin.upperBound / stage.window.width),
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
        let edge = sheet.stage.graph.kind == .side ? sheet.stage.graph.first - 13 : sheet.stage.glass
        ForEach(layout.figures, id: \.frame.minX) { word($0, from: sheet.stage.glass, palette.ink) }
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
        let (leading, trailing) = road.isMirrored ? (stage.glass, edge) : (edge, stage.glass)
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

/// From the curve down to the wind, with its dot. At the first hour there is only the dot.
private struct HourLine: View {
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        let (graph, road) = (sheet.stage.graph, sheet.road)
        let height: @Sendable (CGFloat) -> CGFloat = { [line = sheet.layout.line] in line.y(at: graph.x(Double($0))) }
        let foot = sheet.stage.isStacked ? graph.rain + graph.rainRoom : graph.wind + 18
        let spot = sheet.spot(hour)
        Rectangle()
            .fill(Color(sheet.palette.ink).opacity(0.5))
            .frame(width: 1.5, height: foot)
            .visualEffect { line, space in
                let hour = road.place(at: space.bounds(of: .scrollView)?.minX ?? 0)
                return line
                    .opacity(Double(min(hour * 2, 1)))
                    .offset(x: road.x(of: hour) - 0.75, y: height(hour))
            }
            .frame(width: road.content, height: foot, alignment: .topLeading)
            .clipped()
        Circle()
            .fill(Color(spot.map { TemperatureScale.color(celsius: $0.hour.temperature) } ?? sheet.palette.ink2))
            .stroke(Color(sheet.palette.paper), lineWidth: 4)
            .frame(width: 17, height: 17)
            .animation(.linear(duration: 0.15), value: hour)
            .staysAtHour(road, height: height)
    }
}

// MARK: What stands still over the hours

/// The one sky behind the clock, the place and "Now".
private struct HourHead: View {
    let sheet: HourSheet
    let hour: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let (stage, graph) = (sheet.stage, sheet.stage.graph)
        let end = stage.melt?.upperBound ?? 0
        let head = sheet.names.heads[sheet.road.held(hour)]
        // The sky mixes in light, a gradient does not: with four colours nobody sees the difference.
        let colors = (0...3).map { part in
            Color(head.light(HourSky.fall(graph.skyShare(end * CGFloat(part) / 3))))
        }
        let from = (stage.melt?.lowerBound ?? 0) / max(end, 1)
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            .animation(reduceMotion ? nil : .linear(duration: 0.3), value: hour)
            .mask {
                LinearGradient(
                    stops: (0...8).map { step in
                        let place = from + (1 - from) * CGFloat(step) / 8
                        return .init(color: .black.opacity(stage.veil(place * end)), location: place)
                    },
                    startPoint: .top, endPoint: .bottom)
            }
            .frame(width: stage.window.width, height: end)
            .staysInWindow()
    }
}

/// Stands over the light hours of its day and stays in view as long as they do.
private struct HourDayName: View {
    let day: HourNames.Day
    let sheet: HourSheet
    let hour: Int

    var body: some View {
        if let seen = day.seen {
            let (road, view) = (sheet.road, sheet.names.view)
            let label = day.label
            let ink = day.inks[road.held(hour)]
            InkedWord(ink: ink) {
                Text(verbatim: label.text).font(label.font.font).tracking(label.font.tracking).fixedSize()
            }
            .frame(width: day.width, height: label.frame.height)
            .visualEffect { [day] name, space in
                let offset = space.bounds(of: .scrollView)?.minX ?? 0
                // It stands still when the hours are pulled beyond their ends.
                let hour = road.hour(at: offset)
                let left = day.left(at: hour * road.step, in: view)
                let place = road.isMirrored ? road.window - left - day.width : left
                return name.offset(x: offset + place, y: label.frame.minY).opacity(road.share(of: seen, atHour: hour))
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

/// What a bounce uncovers beyond both ends: the sky of that hour, and under it the sheet, from where its round
/// corner begins. The readout never hangs in the air.
struct HourEnds: View {
    let sheet: HourSheet
    let isLate: Bool

    var body: some View {
        let (layout, graph) = (sheet.layout, sheet.stage.graph)
        let spot = isLate ? layout.spots.last : layout.spots.first
        let (slot, edge) = (Double(spot?.slot ?? 0), (spot?.point.y ?? graph.top) + 40)
        let light = graph.top - 8
        Canvas { context, size in
            context.fill(
                Path(CGRect(x: 0, y: 0, width: size.width, height: edge + 1)),
                with: .linearGradient(
                    Gradient(colors: (0...8).map { part in
                        Color(layout.sky.light(slot, down: graph.skyShare(graph.horizon * CGFloat(part) / 8)))
                    }),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: graph.horizon)))
            context.fill(
                Path(CGRect(x: 0, y: edge, width: size.width, height: max(size.height - edge, 0))),
                with: .linearGradient(
                    Gradient(colors: [Color(sheet.palette.lit), Color(sheet.palette.paper)]),
                    startPoint: CGPoint(x: 0, y: light), endPoint: CGPoint(x: 0, y: graph.paper)))
        }
    }
}
