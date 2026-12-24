import SwiftUI
import WeatherFrogKit

/// The coming days, one row each. Picking a row picks the day.
struct TenDayList: View {
    let moment: Moment
    let days: [ForecastDay]
    let selected: Date?
    let pick: (Date) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            rows(.stacked)
        } else {
            // The widest that fits without cutting an amount short, the same for all days.
            ViewThatFits(in: .horizontal) {
                rows(.columns)
                rows(.tightColumns)
                rows(.stacked)
            }
        }
    }

    private func rows(_ style: TenDayRow.Style) -> some View {
        // The hours reach a little past the last day, and such a row would be empty. Without any
        // days, as after they expire, the hours are all there is to pick from.
        let whole = days.filter { $0.forecast != nil }
        return VStack(spacing: 2) {
            ForEach(whole.isEmpty ? days : whole) { day in
                Button {
                    pick(day.date)
                } label: {
                    TenDayRow(day: day, timeZone: moment.timeZone, isSelected: day.date == selected, style: style)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(day.date == selected ? .isSelected : [])
            }
        }
    }
}

/// The ten days as a sheet over the pages.
struct TenDaySheet: View {
    let moment: Moment
    let days: [ForecastDay]
    @Binding var selection: Date?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                TenDayList(moment: moment, days: days, selected: selection ?? days.first?.date) { date in
                    selection = date
                    // Also when the row is the day already shown.
                    dismiss()
                }
                    .padding()
            }
            .background(Color(.page))
            .navigationTitle("Ten days")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .foregroundStyle(Color(.ink))
        #if os(macOS)
        .frame(minWidth: 340, idealWidth: 420, minHeight: 440, idealHeight: 520)
        #endif
    }
}

private struct TenDayRow: View {
    enum Style { case columns, tightColumns, stacked }

    let day: ForecastDay
    let timeZone: TimeZone
    let isSelected: Bool
    let style: Style

    @Environment(\.weatherFormat) private var format

    var body: some View {
        Group {
            if style == .stacked {
                StackedDayColumns(name: name, forecast: day.forecast)
            } else {
                DayColumns(
                    name: name, forecast: day.forecast, isSelected: isSelected, isTight: style == .tightColumns)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .background(isSelected ? Color(.card) : .clear, in: .rect(cornerRadius: 10))
        // An outline as well as a fill, so that the chosen day is not told by colour alone.
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(isSelected ? Color(.leaf) : .clear, lineWidth: 1.5) }
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// Not `Text(_:format:)`, which puts the device's own time zone in place of the style's.
    private var name: String { day.date.formatted(.inZone(timeZone).weekday(.abbreviated).day()) }

    private var spoken: Text {
        let weekday = day.date.formatted(.inZone(timeZone).weekday(.wide).day())
        guard let forecast = day.forecast else { return Text(verbatim: weekday) }
        return Text(
            "\(weekday), \(Text(forecast.condition.name)), low \(format.spokenTemperature(forecast.low)), high \(format.spokenTemperature(forecast.high)), chance of precipitation \(format.percent(forecast.precipitationChance)), amount \(format.spokenRainAmount(forecast.precipitationAmount))",
            comment: "Spoken for one day. In order: weekday, condition, low, high, chance of rain or snow, its amount.")
    }
}

/// Fixed widths, so that the rows line up.
private struct DayColumns: View {
    let name: String
    let forecast: DayForecast?
    let isSelected: Bool
    let isTight: Bool

    @ScaledMetric(relativeTo: .body) private var dayWidth = 70
    @ScaledMetric(relativeTo: .body) private var symbolWidth = 30
    @ScaledMetric(relativeTo: .body) private var temperatureWidth = 36
    @Environment(\.weatherFormat) private var format

    var body: some View {
        HStack(spacing: isTight ? 4 : 8) {
            Text(verbatim: name)
                .fontWeight(isSelected ? .bold : .regular)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: dayWidth, alignment: .leading)
            if let forecast {
                WeatherSymbol(name: forecast.symbolName)
                    .font(.title3)
                    .frame(width: symbolWidth)
                Text(format.temperature(forecast.low))
                    .foregroundStyle(Color(.softText))
                    .frame(width: temperatureWidth, alignment: .trailing)
                Text(format.temperature(forecast.high))
                    .bold()
                    .frame(width: temperatureWidth, alignment: .trailing)
                Spacer(minLength: 0)
                DayRain(chance: forecast.precipitationChance, amount: forecast.precipitationAmount)
                    .font(isTight ? .footnote : .subheadline)
                    .lineLimit(1)
            } else {
                Spacer(minLength: 0)
            }
        }
        .monospacedDigit()
    }
}

/// The same in lines, for the largest text.
private struct StackedDayColumns: View {
    let name: String
    let forecast: DayForecast?

    @Environment(\.weatherFormat) private var format

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: name)
                if let forecast {
                    WeatherSymbol(name: forecast.symbolName)
                }
            }
            if let forecast {
                Text(verbatim: "\(format.temperature(forecast.low)) – \(format.temperature(forecast.high))")
                DayRain(chance: forecast.precipitationChance, amount: forecast.precipitationAmount)
                    .font(.subheadline)
            }
        }
    }
}

private struct DayRain: View {
    let chance: Double
    let amount: Double

    @Environment(\.weatherFormat) private var format

    var body: some View {
        let rain = RainText(chance: chance, amount: amount, format: format)
        HStack(spacing: 8) {
            if let chance = rain.chance {
                Text(chance)
                    .foregroundStyle(Color(.rain))
            }
            if let amount = rain.amount {
                Text(amount)
            }
        }
    }
}
