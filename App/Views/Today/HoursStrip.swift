import SwiftUI
import WeatherFrogKit

/// The next 72 hours on one line, to swipe through: the temperature as a line in its own colours, and
/// rain hanging from the hour it falls in.
struct HoursStrip: View {
    let run: HourRun
    let look: HourRun.Look
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    /// Said over the first hours when they are not those of the device's clock.
    let note: LocalizedStringResource?
    /// How many hours the strip is swiped.
    @Binding var column: Int
    @Binding var position: ScrollPosition

    @State private var isMoved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let height = look.hasRain ? run.wetHeight : run.dryHeight
        ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
                HourGround(run: run, palette: palette)
                HourRain(run: run, palette: palette, format: format)
                HourLine(run: run, palette: palette)
                HourTexts(run: run, palette: palette, format: format, timeZone: timeZone)
                DayNames(run: run, palette: palette, timeZone: timeZone, note: note, isMoved: isMoved)
            }
            .frame(width: run.width, height: height, alignment: .topLeading)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { 
                SpokenHours(run: run, format: format, timeZone: timeZone, note: note)
            }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .plainScrollEdge()
        .onScrollGeometryChange(for: Int.self) {
            Int(($0.contentOffset.x / HourRun.column).rounded())
        } action: { _, new in
            column = new
        }
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.x > 8 } action: { _, new in isMoved = new }
        .frame(height: height)
        .mask { TrailingFade() }
        .animation(reduceMotion ? nil : .timingCurve(0.3, 0.8, 0.3, 1, duration: 0.35), value: look.hasRain)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Hour by hour", comment: "Spoken heading over the list of hours."))
    }
}

/// The strip goes on beyond the edge of the page.
private struct TrailingFade: View {
    var body: some View {
        HStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: 56)
        }
    }
}

extension HourRun {
    /// The colours of the temperatures along the line, for a shape as wide as the run.
    fileprivate var colors: LinearGradient {
        let first = stops.first?.x ?? 0
        let last = stops.last?.x ?? 0
        let stops = stops.map { stop in
            Gradient.Stop(
                color: Color(TemperatureScale.color(celsius: stop.hour.temperature)),
                location: last > first ? (stop.x - first) / (last - first) : 0)
        }
        return LinearGradient(
            stops: stops, startPoint: UnitPoint(x: first / width, y: 0), endPoint: UnitPoint(x: last / width, y: 0))
    }
}

/// The light of the line on the paper under it.
private struct HourGround: View {
    let run: HourRun
    let palette: Palette

    var body: some View {
        Path(run.ground)
            .fill(run.colors)
            .frame(width: run.width, height: run.labels)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(palette.isDark ? 0.34 : 0.3), location: run.top / run.labels),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
            }
            .mask {
                HStack(spacing: 0) {
                    LinearGradient(
                        stops: [.init(color: .clear, location: 0.12), .init(color: .black, location: 1)],
                        startPoint: .leading, endPoint: .trailing)
                        .frame(width: HourRun.lead + 34)
                    Color.black
                }
            }
    }
}

private struct HourLine: View {
    let run: HourRun
    let palette: Palette

    var body: some View {
        Path(run.line)
            .stroke(run.colors, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        if run.startsNow, let now = run.stops.first {
            Circle()
                .fill(Color(TemperatureScale.color(celsius: now.hour.temperature)))
                .stroke(Color(palette.paper), lineWidth: 4)
                .frame(width: 17, height: 17)
                .position(x: now.x, y: now.y)
        }
    }
}

/// Rain or snow, as long as its millimetres. One gradient over all columns, so that a drizzle stays pale.
private struct HourRain: View {
    let run: HourRun
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        let wet = run.isWetOnlyNow(isWet: format.showsRain)
            ? [] : run.stops.filter { format.showsRain($0.hour) }
        let color = Color(palette.rain)
        Path { path in
            for stop in wet {
                let drop = CGRect(x: stop.x - 14, y: 0, width: 28, height: run.drop(stop.hour.precipitationAmount))
                path.addPath(
                    UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9).path(in: drop))
            }
        }
        .fill(LinearGradient(colors: [color.opacity(0.3), color], startPoint: .top, endPoint: .bottom))
        .frame(width: run.width, height: run.rainRoom)
        .offset(y: run.rain)
        ForEach(wet) { stop in
            VStack(spacing: 0) {
                RainAmount(text: format.rainAmount(stop.hour.precipitationAmount), scale: run.textScale)
                    .foregroundStyle(Color(palette.blue))
                Text(verbatim: format.percent(stop.hour.precipitationChance))
                    .font(.system(size: 12 * run.textScale, weight: .medium))
                    .foregroundStyle(Color(palette.ink2))
            }
            .modifier(InColumn())
            .position(
                x: stop.x, y: run.rain + run.drop(stop.hour.precipitationAmount) + 19 * run.textScale)
        }
    }
}

extension WeatherFormat {
    fileprivate func showsRain(_ hour: HourForecast) -> Bool { showsRain(hour.precipitationAmount) }
}

/// An amount whose unit takes less room than its number.
private struct RainAmount: View {
    let text: String
    let scale: CGFloat

    var body: some View {
        // The number and its unit, whatever the space between them is in this language.
        let parts = text.split(maxSplits: 1, whereSeparator: \.isWhitespace).map(String.init)
        HStack(alignment: .firstTextBaseline, spacing: 1.5) {
            Text(verbatim: parts.first ?? "")
                .font(.system(size: 13 * scale, weight: .semibold))
            if parts.count > 1 {
                Text(verbatim: parts[1])
                    .font(.system(size: 11 * scale, weight: .medium))
            }
        }
    }
}

/// Keeps a text within its own hour, narrower where it would run into the next one.
private struct InColumn: ViewModifier {
    func body(content: Content) -> some View {
        content
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: HourRun.column - 3)
    }
}

private struct HourTexts: View {
    let run: HourRun
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone

    var body: some View {
        let scale = run.textScale
        let isWetOnlyNow = run.isWetOnlyNow(isWet: format.showsRain)
        ForEach(run.stops) { stop in
            let isNow = run.startsNow && stop.id == run.stops.first?.id
            hourLabel(stop, isNow: isNow)
                .font(.system(size: 13 * scale, weight: isNow ? .semibold : .medium))
                .foregroundStyle(Color(isNow ? palette.ink : palette.ink2))
                .modifier(InColumn())
                .position(x: stop.x, y: run.labels + 8 * scale)
            if stop.mark.showsSymbol {
                WeatherSymbol(name: stop.hour.symbolName, palette: palette)
                    .sized(20)
                    .position(x: stop.x, y: stop.y - 24)
            }
            // The rain written beside "now" takes the room of the next two figures, larger text that of more.
            if stop.mark.showsFigure,
               isNow || !isWetOnlyNow || stop.x > HourRun.lead + (0.5 + 2 * scale) * HourRun.column {
                Text(verbatim: format.temperature(stop.hour.temperature))
                    .font(.system(size: 19 * scale, weight: .semibold))
                    .tracking(-0.38)
                    .monospacedDigit()
                    .foregroundStyle(Color(palette.ink))
                    .fixedSize()
                    // The degree sign hangs to the right of the middle.
                    .position(x: stop.x + 2, y: stop.y + 11 + 11 * scale)
            }
        }
        if isWetOnlyNow, let now = run.stops.first {
            RainNow(hour: now.hour, palette: palette, format: format, scale: scale)
                .offset(
                    x: now.x + 8 + CGFloat(format.temperature(now.hour.temperature).count) * 5.5 * scale,
                    y: now.y + 11 + 3 * scale)
        }
    }

    private func hourLabel(_ stop: HourRun.Stop, isNow: Bool) -> Text {
        isNow
            ? Text("Now", comment: "In place of the time, under the running hour.")
            : Text(verbatim: HourName.text(stop.hour.date, timeZone: timeZone, locale: format.locale))
    }
}

/// The rain of the running hour when it is all there is.
private struct RainNow: View {
    let hour: HourForecast
    let palette: Palette
    let format: WeatherFormat
    let scale: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: format.rainAmount(hour.precipitationAmount))
                .fontWeight(.semibold)
                .foregroundStyle(Color(palette.blue))
            Text(verbatim: format.percent(hour.precipitationChance))
                .fontWeight(.medium)
                .foregroundStyle(Color(palette.ink2))
        }
        .font(.system(size: 13 * scale))
        .monospacedDigit()
        .fixedSize()
    }
}

/// The name of a day stays at the left as long as its hours are in view.
private struct DayNames: View {
    let run: HourRun
    let palette: Palette
    let timeZone: TimeZone
    let note: LocalizedStringResource?
    let isMoved: Bool

    var body: some View {
        ForEach(run.days) { day in
            let isFirst = day.id == run.days.first?.id
            let start = isFirst ? 0 : run.stops[day.stops.lowerBound].x - 4
            let end = run.stops[day.stops.upperBound - 1].x + HourRun.column / 2
            HStack(spacing: 12) {
                Text(verbatim: name(day.date))
                    .fontWeight(.semibold)
                    .foregroundStyle(Color(palette.ink))
                // Midnight can be too near for the note to stand before it.
                if hasNote(day) { localTime }
            }
            .modifier(StaysInView(start: start, end: end, y: run.labels - 15 * run.textScale))
            // Now needs no name of its day.
            .opacity(isFirst && !isMoved ? 0 : 1)
        }
        .font(.system(size: 13 * run.textScale))
        if !run.days.contains(where: hasNote) {
            localTime
                .font(.system(size: 13 * run.textScale))
                .offset(x: Stage.margin, y: run.labels - 15 * run.textScale)
        }
    }

    /// Only until the strip is swiped: from then on it would lie over the names.
    private var localTime: some View {
        note.map { Text($0) }
            .fontWeight(.medium)
            .foregroundStyle(Color(palette.ink2))
            .opacity(isMoved ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: isMoved)
    }

    private func hasNote(_ day: HourRun.Day) -> Bool {
        guard note != nil, run.days.count > 1, day == run.days[1] else { return false }
        return run.stops[day.stops.lowerBound].x < 170 * run.textScale
    }

    private func name(_ date: Date) -> String {
        WeekdayName.text(date, timeZone: timeZone)
    }
}

private struct StaysInView: ViewModifier {
    let start: CGFloat
    let end: CGFloat
    let y: CGFloat

    func body(content: Content) -> some View {
        content
            .fixedSize()
            .visualEffect { [start, end] name, proxy in
                let hidden = Stage.margin - proxy.frame(in: .scrollView(axis: .horizontal)).minX
                return name.offset(x: min(max(hidden, 0), max(end - start - proxy.size.width, 0)))
            }
            .offset(x: start, y: y)
    }
}

/// One element for each hour, with a whole sentence, after a word about their clock.
private struct SpokenHours: View {
    let run: HourRun
    let format: WeatherFormat
    let timeZone: TimeZone
    let note: LocalizedStringResource?

    var body: some View {
        if let note {
            // Before the first hour, which begins half a column in front of its middle.
            Color.clear
                .frame(width: HourRun.lead - HourRun.column / 2)
                .accessibilityElement()
                .accessibilityLabel(Text(note))
        }
        ForEach(run.stops) { stop in
            Color.clear
                .frame(width: HourRun.column)
                .accessibilityElement()
                .accessibilityLabel(HourSentence.text(
                    stop.hour, isNow: run.startsNow && stop.id == run.stops.first?.id,
                    isFirstOfDay: run.days.contains {
                        $0.stops.lowerBound > 0 && run.stops[$0.stops.lowerBound] == stop
                    },
                    timeZone: timeZone, format: format))
                .offset(x: stop.x - HourRun.column / 2)
        }
    }
}
