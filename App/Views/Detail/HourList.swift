import SwiftUI
import WeatherFrogKit

/// The hours of one day, in columns.
struct HourList: View {
    let day: ForecastDay
    let allHours: [HourForecast]
    let timeZone: TimeZone
    let now: Date

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.weatherFormat) private var format

    var body: some View {
        let hours = DayPart.hours(of: day.date, in: allHours, timeZone: timeZone, now: now)
            .map { HourLine(hour: $0, timeZone: timeZone, format: format) }
        if !hours.isEmpty {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    LargeHourRows(hours: hours)
                } else {
                    // Columns, unless a longer row would have to be cut short.
                    ViewThatFits(in: .horizontal) {
                        HourGrid(hours: hours)
                        LargeHourRows(hours: hours)
                    }
                }
            }
            // One element for each hour, with a whole sentence.
            .accessibilityRepresentation {
                VStack {
                    // Only spoken: the hours need no title on screen, but a heading to jump to.
                    Text("Hour by hour", comment: "Spoken heading over the list of hours.")
                        .accessibilityAddTraits(.isHeader)
                    ForEach(hours) { hour in
                        Text(hour.spoken)
                    }
                }
            }
        }
    }
}

/// One hour, put into words once.
private struct HourLine: Identifiable {
    let id: Date
    let time: String
    let symbolName: String
    let condition: WeatherCondition
    let temperature: String
    let spokenTemperature: String
    let rain: RainText
    let wind: String
    let spokenAmount: String?
    let spokenWind: String
    let windDirection: Double

    init(hour: HourForecast, timeZone: TimeZone, format: WeatherFormat) {
        id = hour.date
        time = hour.date.formatted(.inZone(timeZone).hour().minute())
        symbolName = hour.symbolName
        condition = hour.condition
        temperature = format.temperature(hour.temperature)
        spokenTemperature = format.spokenTemperature(hour.temperature)
        rain = RainText(chance: hour.precipitationChance, amount: hour.precipitationAmount, format: format)
        spokenAmount = rain.amount == nil ? nil : format.spokenRainAmount(hour.precipitationAmount)
        wind = format.windSpeed(hour.wind.speed)
        spokenWind = format.spokenWindSpeed(hour.wind.speed)
        windDirection = hour.wind.direction
    }

    var spoken: String {
        let precipitation = switch (rain.chance, spokenAmount) {
        case (let chance?, let amount?):
            String(localized: "chance of precipitation \(chance), amount \(amount)", comment: "Spoken for one hour.")
        case (let chance?, nil):
            String(localized: "chance of precipitation \(chance)", comment: "Spoken for one hour.")
        case (nil, let amount?):
            String(localized: "precipitation \(amount)", comment: "Spoken for one hour. The variable is an amount.")
        case (nil, nil):
            String(localized: "dry", comment: "In place of a chance and an amount when neither rain nor snow is expected.")
        }
        let breeze = String(localized: "wind \(spokenWind)", comment: "Spoken for one hour. A speed with its unit.")
        return [time, String(localized: condition.name), spokenTemperature, precipitation, breeze]
            .joined(separator: ", ")
    }
}

private struct HourGrid: View {
    let hours: [HourLine]

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 0) {
            ForEach(hours) { hour in
                Divider()
                    .overlay(Color(.line))
                GridRow {
                    Text(hour.time)
                        .monospacedDigit()
                    WeatherSymbol(name: hour.symbolName)
                        .font(.title3)
                        .gridColumnAlignment(.center)
                    Text(hour.temperature)
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .gridColumnAlignment(.trailing)
                    RainCell(rain: hour.rain)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .gridColumnAlignment(.trailing)
                    WindCell(speed: hour.wind, direction: hour.windDirection)
                        .gridColumnAlignment(.trailing)
                }
                .lineLimit(1)
                .frame(minHeight: 46)
            }
        }
    }
}

/// Two lines for each hour, where five columns do not fit.
private struct LargeHourRows: View {
    let hours: [HourLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(hours) { hour in
                VStack(alignment: .leading, spacing: 4) {
                    Divider()
                        .overlay(Color(.line))
                    HStack {
                        Text(hour.time)
                        WeatherSymbol(name: hour.symbolName)
                        Spacer(minLength: 8)
                        Text(hour.temperature)
                            .bold()
                    }
                    RainCell(rain: hour.rain)
                    WindCell(speed: hour.wind, direction: hour.windDirection)
                }
            }
        }
    }
}

private struct RainCell: View {
    let rain: RainText

    var body: some View {
        if rain.isDry {
            Text("dry", comment: "In place of a chance and an amount when neither rain nor snow is expected.")
                .foregroundStyle(Color(.softText))
        } else {
            HStack(spacing: 8) {
                if let chance = rain.chance {
                    Text(chance)
                        .foregroundStyle(Color(.rain))
                }
                if let amount = rain.amount {
                    Text(amount)
                }
            }
            .monospacedDigit()
        }
    }
}

/// An arrow pointing where the wind blows to, and its speed.
private struct WindCell: View {
    let speed: String
    let direction: Double

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "arrow.up")
                .imageScale(.small)
                // The direction says where the wind comes from.
                .rotationEffect(.degrees(direction + 180))
            Text(speed)
                .monospacedDigit()
        }
        .foregroundStyle(Color(.softText))
    }
}
