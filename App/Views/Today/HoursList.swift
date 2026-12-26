import SwiftUI
import WeatherFrogKit

/// The hours of one day under each other, for the largest text sizes. The line of the strip runs down
/// beside them.
struct HoursList: View {
    let run: HourRun
    /// The day to show, or `nil` for the first one.
    let day: Date?
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    let note: LocalizedStringResource?
    let showToday: () -> Void

    var body: some View {
        let shown = run.days.first { $0.date == day } ?? run.days.first
        if let shown {
            let isFirst = shown == run.days.first
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: isFirst && run.startsNow
                    ? String(localized: "Today", comment: "Over the hours of the running day.")
                    : WeekdayName.text(shown.date, timeZone: timeZone))
                    .font(.footnote.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if let note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(Color(palette.ink2))
                }
                OneTextSize {
                    HourTable(
                        stops: Array(run.stops[shown.stops]), startsNow: isFirst && run.startsNow, palette: palette,
                        format: format, timeZone: timeZone)
                }
                if !isFirst {
                    Button(action: showToday) {
                        Text("Today", comment: "Over the hours of the running day.")
                            .font(.body.weight(.semibold))
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color(palette.blue))
                }
            }
            .foregroundStyle(Color(palette.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Stage.margin)
        }
    }
}

private struct HourTable: View {
    let stops: [HourRun.Stop]
    let startsNow: Bool
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 0) {
            ForEach(stops) { stop in
                let isNow = startsNow && stop.id == stops.first?.id
                GridRow {
                    LinePiece(stop: stop, stops: stops, isNow: isNow, palette: palette)
                        .accessibilityHidden(true)
                    time(stop, isNow: isNow)
                        .fontWeight(isNow ? .semibold : .regular)
                        .foregroundStyle(Color(isNow ? palette.ink : palette.ink2))
                        .padding(.vertical, 4)
                        .accessibilityHidden(true)
                    WeatherSymbol(name: stop.hour.symbolName, palette: palette)
                        .imageScale(.small)
                        .gridColumnAlignment(.center)
                        .accessibilityHidden(true)
                    Text(verbatim: format.temperature(stop.hour.temperature))
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // The widest cell speaks for the hour. On the row it would be said once for each cell.
                        .accessibilityLabel(HourSentence.text(
                            stop.hour, isNow: isNow, isFirstOfDay: false, timeZone: timeZone, format: format))
                }
                if format.showsRain(stop.hour.precipitationAmount) {
                    // Not a row of the grid: as a cell over three columns it makes them wider than the page.
                    HStack(spacing: 8) {
                        LineThrough(stop: stop, stops: stops)
                            .frame(width: LinePiece.width, alignment: .leading)
                        RainLine(hour: stop.hour, palette: palette, format: format)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                }
            }
        }
        .font(.body)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }

    private func time(_ stop: HourRun.Stop, isNow: Bool) -> Text {
        isNow
            ? Text("Now", comment: "In place of the time, under the running hour.")
            : Text(verbatim: HourName.text(stop.hour.date, timeZone: timeZone, locale: format.locale))
    }
}

private struct RainLine: View {
    let hour: HourForecast
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        HStack(spacing: 14) {
            Text(verbatim: format.rainAmount(hour.precipitationAmount))
                .fontWeight(.semibold)
                .foregroundStyle(Color(palette.blue))
            Text(verbatim: format.percent(hour.precipitationChance))
                .fontWeight(.medium)
                .foregroundStyle(Color(palette.ink2))
        }
        .font(.footnote)
    }
}

/// The part of the line beside one hour, from half way after the hour before to half way before the next.
private struct LinePiece: View {
    static let width: CGFloat = 20

    let stop: HourRun.Stop
    let stops: [HourRun.Stop]
    let isNow: Bool
    let palette: Palette

    var body: some View {
        let color = Color(TemperatureScale.color(celsius: stop.hour.temperature))
        GeometryReader { space in
            let index = stops.firstIndex(of: stop) ?? 0
            let before = stop.isStart || index == 0 ? nil : stops[index - 1]
            let after = index + 1 < stops.count && !stops[index + 1].isStart ? stops[index + 1] : nil
            let middle = space.size.height / 2
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [HourColor.between(before ?? stop, stop), color], startPoint: .top, endPoint: .bottom)
                    .opacity(before == nil ? 0 : 1)
                    .frame(height: middle)
                LinearGradient(
                    colors: [color, HourColor.between(stop, after ?? stop)], startPoint: .top, endPoint: .bottom)
                    .opacity(after == nil ? 0 : 1)
            }
            .frame(width: 5)
            .position(x: 6, y: middle)
            Circle()
                .fill(color)
                .stroke(Color(palette.paper), lineWidth: isNow ? 4 : 0)
                .frame(width: isNow ? 17 : 5)
                .position(x: 6, y: middle)
        }
        .frame(width: Self.width)
        .gridCellUnsizedAxes(.vertical)
    }
}

/// The line beside the rain of an hour, on its way to the next one.
private struct LineThrough: View {
    let stop: HourRun.Stop
    let stops: [HourRun.Stop]

    var body: some View {
        let index = stops.firstIndex(of: stop) ?? 0
        let after = index + 1 < stops.count && !stops[index + 1].isStart ? stops[index + 1] : nil
        Rectangle()
            .fill(HourColor.between(stop, after ?? stop))
            .frame(width: 5)
            .padding(.leading, 3.5)
            .opacity(after == nil ? 0 : 1)
    }
}

private enum HourColor {
    static func between(_ first: HourRun.Stop, _ second: HourRun.Stop) -> Color {
        Color(TemperatureScale.color(celsius: (first.hour.temperature + second.hour.temperature) / 2))
    }
}
