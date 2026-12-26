import SwiftUI
import WeatherFrogKit

/// What a day tells once it is open, on the paper beside the river.
struct OpenDay: View {
    /// The start of the day.
    let date: Date
    let day: DayForecast
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let palette: Palette
    let format: WeatherFormat
    let stretch: RiverStretch
    let isStacked: Bool
    let showHours: ((Date) -> Void)?

    var body: some View {
        let allHours = forecast.hours?.value ?? []
        let hours = DayPart.hours(of: date, in: allHours, timeZone: timeZone, now: now)
        let course = DayCourse(hours, reach: stretch.day)
        // Only for a day the strip of hours reaches.
        let end = HourRun.end(for: allHours, now: now)
        let button = hours.contains { $0.date < end } ? showHours : nil
        VStack(alignment: .leading, spacing: 0) {
            DayHead(
                date: date, day: day, timeZone: timeZone, comparison: comparison, showsChance: hours.isEmpty,
                palette: palette, format: format)
                .frame(maxWidth: textWidth, alignment: .leading)
                .padding(.leading, 20)
            // The largest text has the hours for this, and no river to draw on.
            if !isStacked, let course {
                DayRun(
                    course: course, parts: DayPart.parts(of: date, hours: allHours, timeZone: timeZone, now: now),
                    date: date, timeZone: timeZone, palette: palette, format: format, stretch: stretch)
            }
            DayFacts(sun: sun, wind: day.wind, palette: palette, format: format)
                .frame(maxWidth: textWidth, alignment: .leading)
                .padding(.leading, 20)
                .padding(.top, 16)
                .padding(.bottom, button == nil ? 18 : 0)
            if let button {
                HoursButton(palette: palette, hasSymbol: !isStacked) { button(date) }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 8)
            }
        }
        .font(isStacked ? .body : .subheadline)
        .tracking(-0.15)
        .foregroundStyle(Color(palette.ink2))
        .fixedSize(horizontal: false, vertical: true)
    }

    private var textWidth: CGFloat { isStacked ? .infinity : 188 * stretch.scale.text }

    private var sun: SunLabels {
        let arc = SunArc(
            day: LocalDay(date, timeZone: timeZone).interval, place: forecast.place, daylight: Daylight(day.sun))
        return SunLabels(day.sun, kind: arc.kind, timeZone: timeZone, locale: format.locale)
    }

    private var comparison: String? {
        DayComparison(day: day, days: forecast.days?.value ?? [], timeZone: timeZone, unit: format.temperatureUnit)?
            .text(format, now: now)
    }
}

/// The date, the sky in words and how the day differs from the one before.
private struct DayHead: View {
    let date: Date
    let day: DayForecast
    let timeZone: TimeZone
    let comparison: String?
    /// Without hours nothing else would say how likely rain is.
    let showsChance: Bool
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        SmallLines {
            Text(date.formatted(.inZone(timeZone).day().month(.wide)))
            Text(day.condition.name)
                .fontWeight(.semibold)
                .foregroundStyle(Color(palette.ink))
            if let comparison {
                Text(comparison)
            }
            if showsChance, !format.showsRain(day.precipitationAmount) {
                Text(
                    "Chance of precipitation \(format.percent(day.precipitationChance))",
                    comment: "The variable is a percentage.")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Morning, day and evening, beside the line of the temperature in the river.
private struct DayRun: View {
    let course: DayCourse
    let parts: [DayPart]
    let date: Date
    let timeZone: TimeZone
    let palette: Palette
    let format: WeatherFormat
    let stretch: RiverStretch

    /// Height of one hour.
    private static let hour: CGFloat = 6
    private static let row: CGFloat = 22

    var body: some View {
        let text = stretch.scale.text
        let hour = Self.hour * text
        let row = Self.row * text
        let places = course.places(
            of: parts.map(\.name), day: date, timeZone: timeZone, gap: Self.row / Self.hour)
        let end = max(course.length, (places.last ?? 0) + 1) * hour + 8
        ZStack(alignment: .topLeading) {
            CourseLine(course: course, stretch: stretch, hour: hour)
            ForEach(Array(zip(parts, places)), id: \.0.id) { part, place in
                PartLine(part: part, palette: palette, format: format, text: text)
                    .frame(height: row)
                    .padding(.top, max(0, place * hour + Self.top - row / 2))
            }
            .padding(.leading, 20)
        }
        .frame(maxWidth: .infinity, minHeight: end + Self.top, alignment: .topLeading)
        // A day that starts at night has empty room over its morning already.
        .padding(.top, startsEarly ? -17 : 11)
    }

    /// So that a part at the very beginning does not reach over the edge.
    private static let top: CGFloat = 5

    private var startsEarly: Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.component(.hour, from: course.start) < 6
    }
}

private struct PartLine: View {
    let part: DayPart
    let palette: Palette
    let format: WeatherFormat
    /// Text size over the usual one.
    let text: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            Text(part.name.title)
                .frame(width: 68 * text, alignment: .leading)
            Text(format.temperature(part.temperature))
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color(palette.ink))
                .frame(width: 47 * text, alignment: .leading)
                .accessibilityLabel(format.spokenTemperature(part.temperature))
            WeatherSymbol(name: part.symbolName, palette: palette)
                .sized(14 * text)
                .frame(width: 22 * text)
                .padding(.trailing, 8 * text)
                .accessibilityLabel(Text(part.condition.name))
            if part.showsChance {
                Text(format.percent(part.precipitationChance))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color(palette.blue))
                    .accessibilityLabel(Text(
                        "Chance of precipitation \(format.percent(part.precipitationChance))",
                        comment: "The variable is a percentage."))
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

private struct CourseLine: View {
    let course: DayCourse
    let stretch: RiverStretch
    let hour: CGFloat

    var body: some View {
        GeometryReader { space in
            let banks = stretch.scale.banks(stretch.day, width: space.size.width)
            let line = course.path(between: banks, hour: hour)
            ZStack {
                line.stroke(.black.opacity(0.16), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                line.stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            .offset(y: 5)
        }
        .drawnFromLeft()
        .accessibilityHidden(true)
    }
}

/// The sun and the wind of the day.
private struct DayFacts: View {
    let sun: SunLabels
    let wind: Wind
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !sunLines.isEmpty {
                SmallLines {
                    ForEach(sunLines.indices, id: \.self) { sunLines[$0] }
                }
                .accessibilityElement(children: .combine)
            }
            if let speed {
                SmallLines {
                    if let from = WindFrom(wind) {
                        Text(from.line(locale: format.locale))
                    }
                    speed
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var sunLines: [Text] {
        if let whole = sun.wholeDay { return [Text(whole)] }
        return [
            sun.sunrise.map { Text("Sunrise \(strong($0))", comment: "The variable is a time of day.") },
            sun.sunset.map { Text("Sunset \(strong($0))", comment: "The variable is a time of day.") },
            sun.length.map {
                Text("Daylight \(strong($0))", comment: "Time from sunrise to sunset, as in Daylight 16 h 20 min.")
            },
        ].compactMap(\.self)
    }

    private var speed: Text? {
        guard wind.speed.isFinite else { return nil }
        let speed = strong(format.windSpeed(wind.speed))
        guard let gust = wind.gust, gust.isFinite else { return speed }
        return Text(
            "\(speed), gusts \(format.windParts(gust).value)",
            comment: "Wind speed with its unit, then the speed of gusts without one.")
    }

    private func strong(_ value: String) -> Text {
        // Not broken inside: "16 h 20 min" stays together.
        Text(verbatim: value.replacing(" ", with: "\u{00A0}"))
            .fontWeight(.semibold)
            .foregroundStyle(Color(palette.ink))
    }
}

private struct HoursButton: View {
    let palette: Palette
    let hasSymbol: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if hasSymbol {
                    Image(systemName: "clock.fill")
                        .imageScale(.small)
                }
                Text("Hour by hour")
            }
            .font(.body.weight(.semibold))
            .tracking(-0.34)
            .foregroundStyle(Color(palette.blue))
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
