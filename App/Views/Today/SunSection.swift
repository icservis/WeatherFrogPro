import SwiftUI
import WeatherFrogKit

/// The sun's way over today: where it stands now, when it rises and sets, how long it is up.
struct SunSection: View {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let palette: Palette
    let format: WeatherFormat

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let today = LocalDay(now, timeZone: timeZone)
        let sun = forecast.days?.value.first { today.contains($0.date) }?.sun
        let arc = SunArc(day: today.interval, place: forecast.place, daylight: sun.flatMap(Daylight.init))
        let labels = sun.map { SunLabels($0, kind: arc.kind, timeZone: timeZone, locale: format.locale) }
        VStack(alignment: .leading, spacing: 0) {
            SunHead(
                daylight: typeSize.isAccessibilitySize || arc.kind != .rises ? nil : labels?.daylight,
                palette: palette)
            SunWay(arc: arc, now: now, sun: sun, labels: typeSize.isAccessibilitySize ? nil : labels, palette: palette)
            if typeSize.isAccessibilitySize, let labels {
                SunList(labels: labels, palette: palette)
            }
        }
        .foregroundStyle(Color(palette.ink))
    }
}

private struct SunHead: View {
    let daylight: String?
    let palette: Palette

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle(text: Text("Today"))
                Spacer(minLength: 12)
                length
            }
            VStack(alignment: .leading) {
                SectionTitle(text: Text("Today"))
                length
            }
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder private var length: some View {
        if let daylight {
            Text(daylight)
                .font(.subheadline)
                .tracking(-0.15)
                .monospacedDigit()
                .foregroundStyle(Color(palette.ink2))
        }
    }
}

/// For the largest text the times stand under the drawing.
private struct SunList: View {
    let labels: SunLabels
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let whole = labels.wholeDay {
                // The line of the polar night ends close over it.
                Text(whole).font(.title2.weight(.medium)).padding(.top, 12)
            }
            if let time = labels.sunrise { SunPair(name: Text("Sunrise"), value: time, palette: palette) }
            if let time = labels.sunset { SunPair(name: Text("Sunset"), value: time, palette: palette) }
            if let length = labels.length {
                SunPair(
                    name: Text("Daylight", comment: "Time from sunrise to sunset."), value: length, palette: palette)
            }
        }
        .padding(.horizontal, 20)
    }
}

private struct SunPair: View {
    let name: Text
    let value: String
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            name.font(.subheadline).foregroundStyle(Color(palette.ink2))
            Text(value).font(.title2.weight(.medium))
        }
        .accessibilityElement(children: .combine)
    }
}
