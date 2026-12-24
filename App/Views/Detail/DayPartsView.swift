import SwiftUI
import WeatherFrogKit

/// Morning, day and evening at a glance. A day without hours left shows its summary instead.
struct DayPartsView: View {
    let day: ForecastDay
    let allHours: [HourForecast]
    let timeZone: TimeZone
    let now: Date

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let parts = DayPart.parts(of: day.date, hours: allHours, timeZone: timeZone, now: now)
        if !parts.isEmpty {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                ForEach(parts) { part in
                    PartColumn(
                        title: part.name.title, symbolName: part.symbolName, condition: part.condition,
                        temperature: WeatherText.temperature(part.temperature),
                        spokenTemperature: WeatherText.spokenTemperature(part.temperature),
                        chance: part.precipitationChance)
                }
            }
        } else if let forecast = day.forecast {
            PartColumn(
                title: "Whole day", symbolName: forecast.symbolName, condition: forecast.condition,
                temperature: "\(WeatherText.temperature(forecast.low)) – \(WeatherText.temperature(forecast.high))",
                spokenTemperature: String(localized: "Low \(WeatherText.spokenTemperature(forecast.low)), high \(WeatherText.spokenTemperature(forecast.high))", comment: "Lowest and highest temperature of a day, in that order."),
                chance: forecast.precipitationChance)
        }
    }
}

extension DayPart.Name {
    fileprivate var title: LocalizedStringResource {
        switch self {
        case .morning: "Morning"
        case .day: LocalizedStringResource("Day", comment: "The part of the day between morning and evening.")
        case .evening: "Evening"
        }
    }
}

private struct PartColumn: View {
    let title: LocalizedStringResource
    let symbolName: String
    let condition: WeatherCondition
    let temperature: String
    let spokenTemperature: String
    let chance: Double

    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = 42

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.subheadline)
            WeatherSymbol(name: symbolName)
                .font(.system(size: symbolSize))
                // All the same height, so that the temperatures line up.
                .frame(height: symbolSize * 1.25)
                .accessibilityLabel(Text(condition.name))
            Text(temperature)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .accessibilityLabel(spokenTemperature)
            if chance >= RainText.smallestChance {
                Label(WeatherText.percent(chance), systemImage: "drop.fill")
                    .font(.footnote)
                    .foregroundStyle(Color(.rain))
                    .accessibilityLabel(Text("Chance of precipitation \(WeatherText.percent(chance))", comment: "The variable is a percentage."))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
