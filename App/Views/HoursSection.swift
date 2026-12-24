import SwiftUI
import WeatherFrogKit

struct HoursSection: View {
    let hours: [HourForecast]
    let timeZone: TimeZone
    let now: Date

    var body: some View {
        Card(title: "Next 24 hours") {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(nextDay) { hour in
                        HourCell(hour: hour, timeZone: timeZone)
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }

    private var nextDay: ArraySlice<HourForecast> {
        let hourAgo = now.addingTimeInterval(-60 * 60)
        return hours.drop { $0.date <= hourAgo }.prefix(24)
    }
}

private struct HourCell: View {
    let hour: HourForecast
    let timeZone: TimeZone

    var body: some View {
        VStack(spacing: 6) {
            Text(time)
                .font(.subheadline)
            WeatherSymbol(name: hour.symbolName)
                .font(.title2)
                .frame(minHeight: 30)
            Text(temperature)
                .font(.headline)
            Text(chance)
                .font(.caption)
                .foregroundStyle(Color(.leafText))
            Text(amount)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(
            "\(time), \(Text(hour.condition.name)), \(temperature), chance of precipitation \(chance), amount \(amount)",
            comment: "Spoken for one hour. In order: time, condition, temperature, chance of rain or snow, its amount."))
    }

    private var time: String { hour.date.formatted(.inZone(timeZone).hour().minute()) }
    private var temperature: String { WeatherText.temperature(hour.temperature) }
    private var chance: String { WeatherText.percent(hour.precipitationChance) }
    private var amount: String { WeatherText.rainAmount(hour.precipitationAmount) }
}
