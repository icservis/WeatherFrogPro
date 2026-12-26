import SwiftUI
import WeatherFrogKit
import WidgetKit

/// Draws a plan.
struct WidgetDrawing: View {
    let content: WidgetContent
    let plan: WidgetPlan
    let look: WidgetLook

    private var isAwake: Bool { content.state != .asleep }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let ledge = plan.ledge { WidgetLedge(ledge: ledge, width: plan.size.width) }
            if let number = plan.number {
                WidgetNumber(figure: number.figure, look: look).offset(x: number.x, y: number.y)
            }
            ForEach(Array(plan.sheets.enumerated()), id: \.offset) { index, sheet in
                WidgetSheet(
                    sheet: sheet, frog: index == 0 ? plan.frog : nil, isAwake: isAwake, castOffset: castOffset,
                    look: look)
            }
            if let field = plan.field {
                Capsule()
                    .fill(look.isFlat ? .white.opacity(0.14)
                        : look.palette.isDark ? .white.opacity(0.09) : Color(LinearColor(hex: 0x14283c)).opacity(0.075))
                    .frame(width: field.width, height: field.height)
                    .offset(x: field.minX, y: field.minY)
            }
            if let days = plan.days { WidgetRiver(days: days, look: look) }
            if let hours = plan.hours { WidgetWarmthLine(hours: hours, look: look) }
            if let frog = plan.frog { WidgetFrog(frog: frog, isAwake: isAwake, look: look) }
            ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                WidgetSymbol(symbol: symbol, look: look)
            }
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                WidgetLineView(line: line, look: look)
            }
            if let mark = plan.mark { WidgetMark(mark: mark, source: content.source, look: look) }
            if let link = content.warningLink, let sheet = plan.sheets.first(where: \.isWarning) {
                // Small widgets have no links of their own. For them the whole widget is one.
                Link(destination: link) { Color.clear.contentShape(.rect) }
                    .frame(width: sheet.frame.width, height: warningHeight(sheet))
                    .offset(x: sheet.frame.minX, y: sheet.frame.minY)
            }
        }
        .frame(width: plan.size.width, height: plan.size.height, alignment: .topLeading)
    }

    private var symbols: [WidgetPlan.Symbol] { plan.symbols + (plan.hours?.symbols ?? []) + (plan.days?.symbols ?? []) }
    private var lines: [WidgetPlan.Line] { plan.lines + (plan.hours?.lines ?? []) + (plan.days?.lines ?? []) }

    /// Down to the paper with the hours, if there is one.
    private func warningHeight(_ sheet: WidgetPlan.Sheet) -> CGFloat {
        (plan.sheets.last { !$0.isWarning }?.frame.minY ?? sheet.frame.maxY) - sheet.frame.minY
    }

    /// The light comes from the sun on the left, or from the dusk on the right.
    private var castOffset: CGFloat {
        switch content.state {
        case .noPlace: 3
        case .asleep: 0
        case .weather(let weather):
            switch weather.scenery.backdrop {
            case .sun: 3
            case .night, .frost: -1.5
            case .heat, .rain, .cloud: 0
            }
        }
    }
}

/// One line, exactly as it was measured.
private struct WidgetLineView: View {
    let line: WidgetPlan.Line
    let look: WidgetLook

    var body: some View {
        let frame = line.frame
        // A name may lose its end. Everything else keeps its own width, whatever a rounding says.
        let isCut = line.room.map { line.type.width(of: line.text) > $0 } ?? false
        Text(verbatim: line.text)
            .font(line.type.font)
            .tracking(line.type.kerning)
            .lineLimit(1)
            .truncationMode(.tail)
            .fixedSize(horizontal: !isCut, vertical: true)
            .foregroundStyle(look.color(line.ink))
            .widgetAccentable(line.ink == .blue)
            .frame(width: frame.width, height: frame.height, alignment: alignment)
            .offset(x: frame.minX, y: frame.minY)
    }

    private var alignment: Alignment {
        switch line.side {
        case .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}

private struct WidgetSymbol: View {
    let symbol: WidgetPlan.Symbol
    let look: WidgetLook

    var body: some View {
        image
            .font(.system(size: symbol.size * share, weight: symbol.ink == nil ? .regular : .semibold))
            .fixedSize()
            .position(symbol.middle)
    }

    /// A cloud with the sun beside it is much wider than the rest, and all are to look the same size.
    private var share: CGFloat {
        guard symbol.ink == nil else { return 1 }
        return symbol.name.hasPrefix("cloud.sun") || symbol.name.hasPrefix("cloud.moon") ? 0.83 : 0.93
    }

    @ViewBuilder private var image: some View {
        if let ink = symbol.ink {
            Image(systemName: symbol.name).foregroundStyle(look.color(ink))
        } else {
            WeatherSymbol(name: symbol.name, palette: look.palette, flatAccent: look.isFlat ? look.accent : nil)
        }
    }
}

private struct WidgetNumber: View {
    let figure: TemperatureFigure
    let look: WidgetLook

    var body: some View {
        var path = figure.outline
        path.addPath(figure.ring)
        return Group {
            if look.isFlat {
                path.fill(.white)
            } else {
                FigurePaint(path: path, scale: figure.height / Stage.figureHeight, palette: look.palette)
            }
        }
        .frame(width: figure.width, height: figure.height, alignment: .topLeading)
    }
}

/// The paper, or the orange of a warning, with a lit upper edge and the frog's shadow.
private struct WidgetSheet: View {
    let sheet: WidgetPlan.Sheet
    let frog: WidgetPlan.Frog?
    let isAwake: Bool
    let castOffset: CGFloat
    let look: WidgetLook

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: sheet.corner, topTrailingRadius: sheet.corner, style: .circular)
        ZStack(alignment: .topLeading) {
            shape.fill(paint)
            if !look.isFlat, let frog { cast(frog) }
            edge(shape)
        }
        .frame(width: sheet.frame.width, height: sheet.frame.height, alignment: .topLeading)
        .clipShape(shape)
        .offset(x: sheet.frame.minX, y: sheet.frame.minY)
    }

    private var paint: AnyShapeStyle {
        if look.isFlat { return AnyShapeStyle(.white.opacity(0.14)) }
        if sheet.isWarning { return AnyShapeStyle(WidgetLook.warning) }
        return AnyShapeStyle(LinearGradient(
            stops: [
                .init(color: Color(look.palette.lit), location: 0),
                .init(color: Color(look.palette.paper), location: min(1, sheet.fall / max(1, sheet.frame.height))),
            ],
            startPoint: .top, endPoint: .bottom))
    }

    private func cast(_ frog: WidgetPlan.Frog) -> some View {
        Image(isAwake ? .frogEdgeOpen : .frogEdgeAsleep)
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(sheet.isWarning ? Color(LinearColor(hex: 0x6b3300)) : Color(look.palette.cast))
            .frame(width: frog.width, height: frog.frame.height)
            .blur(radius: 2.5)
            .opacity(sheet.isWarning ? 0.34 : look.palette.castOpacity)
            .offset(x: frog.x - sheet.frame.minX + castOffset, y: 3.5 - frog.height)
    }

    /// A bright line along the upper edge and a soft glow under it.
    private func edge(_ shape: UnevenRoundedRectangle) -> some View {
        let light = look.isFlat ? 0.55 : look.palette.isDark ? 0.3 : 0.75
        let line = look.isFlat ? 1.5 : 1.0
        return ZStack(alignment: .top) {
            if !look.isFlat {
                LinearGradient(
                    colors: [.white.opacity(light * 0.5), .white.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 4)
            }
            shape
                .path(in: CGRect(origin: .zero, size: sheet.frame.size))
                .upperEdge(line)
                .fill(.white.opacity(light))
        }
    }
}

private struct WidgetFrog: View {
    let frog: WidgetPlan.Frog
    let isAwake: Bool
    let look: WidgetLook

    var body: some View {
        Group {
            if look.isFlat {
                Image(isAwake ? .frogEdgeOpenMono : .frogEdgeAsleepMono)
                    .renderingMode(.template)
                    .resizable()
                    .interpolation(.high)
                    .widgetAccentedRenderingMode(.accented)
                    .foregroundStyle(look.accent)
                    .frame(width: frog.width, height: frog.frame.height)
            } else {
                EdgeFrog(isAwake: isAwake, size: frog.frame.size)
            }
        }
        .offset(x: frog.x, y: frog.frame.minY)
    }
}

/// The edge the frog of the Lock Screen holds. It fades out downwards.
private struct WidgetLedge: View {
    let ledge: WidgetPlan.Ledge
    let width: CGFloat

    var body: some View {
        let size = CGSize(width: width, height: 27)
        UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9, style: .circular)
            .path(in: CGRect(origin: .zero, size: size))
            .upperEdge(1.5)
            .fill(LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.6), location: 0.4 * ledge.fall / size.height),
                    .init(color: .white.opacity(0), location: ledge.fall / size.height),
                ],
                startPoint: .top, endPoint: .bottom))
            .frame(width: size.width, height: size.height)
            .offset(y: ledge.y)
    }
}

private extension Path {
    /// What the same shape, moved down, does not cover.
    func upperEdge(_ height: CGFloat) -> Path {
        subtracting(applying(CGAffineTransform(translationX: 0, y: height)))
    }
}

/// The mark of the weather service, wherever its weather is.
private struct WidgetMark: View {
    let mark: WidgetPlan.Mark
    let source: WidgetContent.Source
    let look: WidgetLook

    var body: some View {
        Group {
            switch source {
            case .service:
                // The service's own way to write its name. Its mark is a picture from the network.
                Text(verbatim: "\u{F8FF} Weather")
                    .font(.system(size: mark.height * 1.05, weight: .semibold))
                    .minimumScaleFactor(0.5)
            case .sample:
                // Never the mark or the name of the service on made-up weather.
                Text(verbatim: "MARK")
                    .font(.system(size: mark.height > 12 ? 11 : 9, weight: .semibold))
                    .tracking(0.02 * 11)
                    .frame(width: mark.width, height: mark.height)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                    }
            }
        }
        .lineLimit(1)
        .foregroundStyle(look.color(mark.ink))
        .frame(width: mark.width, height: mark.height, alignment: mark.side == .leading ? .leading : .trailing)
        .offset(x: mark.x, y: mark.y)
    }
}
