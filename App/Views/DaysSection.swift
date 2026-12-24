import SwiftUI
import WeatherFrogKit

struct DaysSection: View {
    let days: [DayForecast]
    /// Tell whether the sun stays up or down on a day without sunrise and sunset.
    let hours: [HourForecast]
    let timeZone: TimeZone
    let now: Date

    var body: some View {
        Card(title: "Ten days") {
            ForEach(comingDays) { day in
                DayRow(day: day, sun: SunText(day: day, hours: hours, timeZone: timeZone), timeZone: timeZone)
            }
        }
    }
}

extension DaysSection {
    /// Without yesterday, which an older forecast still has after midnight.
    private var comingDays: ArraySlice<DayForecast> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let today = calendar.startOfDay(for: now)
        return days.drop { $0.date < today }.prefix(10)
    }
}

private struct DayRow: View {
    let day: DayForecast
    let sun: SunText
    let timeZone: TimeZone

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    name
                    symbol
                    temperatures
                    Spacer(minLength: 8)
                    rain
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        name
                        symbol
                    }
                    temperatures
                    rain
                }
            }
            if let line = sun.line {
                Text(line)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Divider()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var name: some View {
        // Not `Text(_:format:)`, which puts the device's own time zone in place of the style's.
        Text(verbatim: day.date.formatted(.inZone(timeZone).weekday(.abbreviated)))
            .font(.headline)
    }

    private var symbol: some View {
        WeatherSymbol(name: day.symbolName)
    }

    private var temperatures: some View {
        Text("Low \(low), high \(high)", comment: "Lowest and highest temperature of a day, in that order.")
    }

    private var rain: some View {
        HStack(spacing: 8) {
            Text(chance)
                .foregroundStyle(Color(.leafText))
            Text(amount)
                .foregroundStyle(.secondary)
        }
        .font(.subheadline)
    }

    private var label: Text {
        let weekday = day.date.formatted(.inZone(timeZone).weekday(.wide))
        let summary = Text(
            "\(weekday), \(Text(day.condition.name)), low \(low), high \(high), chance of precipitation \(chance), amount \(amount)",
            comment: "Spoken for one day. In order: weekday, condition, low, high, chance of rain or snow, its amount.")
        guard let line = sun.line else { return summary }
        return Text("\(summary), \(Text(line))", comment: "Spoken for one day. The day's weather, then what the sun does.")
    }

    private var low: String { WeatherText.temperature(day.low) }
    private var high: String { WeatherText.temperature(day.high) }
    private var chance: String { WeatherText.percent(day.precipitationChance) }
    private var amount: String { WeatherText.rainAmount(day.precipitationAmount) }
}
