import SwiftUI
import WeatherFrogKit

/// Everything on one screen: now and the frog, the chart, then the days beside the chosen day.
struct WideForecastView: View {
    /// The most the columns spread.
    private static let contentWidth: CGFloat = 1100
    private static let margin: CGFloat = 24

    let moment: Moment
    let weather: WeatherModel
    /// Of the whole column, which the frog's log runs off.
    let width: CGFloat
    @Binding var selection: Date?

    var body: some View {
        let days = moment.days
        let day = days.first { $0.date == selection } ?? days.first
        let side = max(Self.margin, (width - Self.contentWidth) / 2 + Self.margin)
        ScrollView {
            VStack(spacing: 20) {
                HStack(spacing: 0) {
                    WideHeadline(moment: moment)
                        .padding(.leading, side)
                    Spacer(minLength: 12)
                    Image(.frogOpen)
                        .resizable()
                        .scaledToFit()
                        .frame(width: min(400, width * 0.45))
                        .accessibilityLabel(Text("Frog on a branch, eyes open"))
                }
                VStack(spacing: 20) {
                    WarningList(report: moment.forecast.warnings?.value)
                    if moment.forecast.hours != nil {
                        MeteogramView(forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now)
                            .frame(height: 260)
                    }
                    HStack(alignment: .top, spacing: 32) {
                        TenDayList(moment: moment, days: days, selected: day?.date) { selection = $0 }
                            .frame(maxWidth: .infinity)
                        if let day {
                            DayColumn(moment: moment, day: day)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    WarningNote(
                        report: moment.forecast.warnings?.value, checkedAt: moment.warningsCheckedAt,
                        timeZone: moment.timeZone)
                    #if DEBUG
                    DataCheckIfAsked(forecast: moment.forecast, timeZone: moment.timeZone)
                    #endif
                }
                .padding(.horizontal, side)
            }
            .padding(.vertical, 16)
        }
        .refreshable { await weather.refresh() }
    }
}

private struct WideHeadline: View {
    let moment: Moment

    @ScaledMetric(relativeTo: .largeTitle) private var size = 72

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let headline = moment.headline {
                Text(WeatherText.temperature(headline.temperature))
                    .font(.system(size: size, weight: .heavy, design: .rounded))
                    .accessibilityLabel(WeatherText.spokenTemperature(headline.temperature))
                condition(headline)
                    .font(.headline)
                Text(
                    "Feels like \(WeatherText.temperature(headline.feelsLike)), wind \(WeatherText.windSpeed(headline.wind.speed))",
                    comment: "A temperature and a wind speed with its unit.")
                    .font(.subheadline)
                    .foregroundStyle(Color(.softText))
                if case .hour(let date) = headline.source {
                    Text("Forecast for \(date.formatted(.inZone(moment.timeZone).hour().minute()))",
                         comment: "The numbers are a forecast for this time of day, not an observation.")
                        .font(.footnote)
                        .foregroundStyle(Color(.softText))
                }
            } else {
                Text(verbatim: moment.placeName)
                    .font(.title2.bold())
            }
            if let note = moment.localTimeNote {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color(.softText))
            }
            WeatherCreditView(credit: moment.credit, isCompact: true)
                // The compact form's own margin would set it in from the lines above.
                .padding(.leading, -8)
        }
        .accessibilityElement(children: .contain)
    }

    /// Only a town fits into the sentence. The names of pins read "Near Vienna" or are the person's own.
    private func condition(_ headline: Headline) -> Text {
        if case .town = moment.place.kind {
            Text("\(Text(headline.condition.name)) in \(moment.placeName)", comment: "A condition, then the name of a town.")
        } else {
            Text(headline.condition.name)
        }
    }
}

/// The chosen day beside the list.
private struct DayColumn: View {
    let moment: Moment
    let day: ForecastDay

    var body: some View {
        VStack(spacing: 16) {
            Text(verbatim: day.date.formatted(.inZone(moment.timeZone).weekday(.wide).day().month(.wide)))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            DayPartsView(day: day, allHours: moment.hours, timeZone: moment.timeZone, now: moment.now)
            HourList(day: day, allHours: moment.hours, timeZone: moment.timeZone, now: moment.now)
            SunLine(day: day.forecast, hours: moment.hours, timeZone: moment.timeZone)
        }
    }
}
