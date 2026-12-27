import SwiftUI
import WeatherFrogKit

/// A forecast, arranged by the room there is.
struct ForecastScreen: View {
    let forecast: Forecast
    let place: Place
    let weather: WeatherModel
    let credit: CreditModel.Credit

    /// The day being read, kept here so that it outlives new numbers and a change of layout.
    @State private var selectedDay: Date?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            // With the bars, or hiding them for the chart could undo the reason for hiding them.
            let layout = DetailLayout(
                width: geometry.size.width, height: geometry.size.height + insets.top + insets.bottom,
                hasLargeText: dynamicTypeSize.isAccessibilitySize)
            let timeZone = place.timeZone(startOfDay: forecast.days?.value.first?.date)
            // Hours that are over go when the hour turns, with or without a new answer.
            TimelineView(QuarterHours()) { context in
                let moment = Moment(
                    forecast: forecast, timeZone: timeZone, now: context.date + AppClock.offset,
                    place: place, warningsCheckedAt: weather.warningsCheckedAt, credit: credit)
                switch layout {
                case .chart, .pages:
                    DayPagesView(moment: moment, weather: weather, selection: $selectedDay)
                case .wide:
                    WideForecastView(
                        moment: moment, weather: weather, width: geometry.size.width,
                        trailingBar: insets.trailing, selection: $selectedDay)
                }
            }
        }
    }
}

/// What every layout shows: the forecast as it stands at one moment.
struct Moment {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let place: Place
    let warningsCheckedAt: Date?
    let credit: CreditModel.Credit

    var placeName: String { PlaceText.name(place) }

    var hours: [HourForecast] { forecast.hours?.value ?? [] }

    /// For everything that says "Now" under an hour.
    var measuredHours: [HourForecast] { forecast.measuredHours(at: now) }

    /// Today at least, so that current weather or a warning still has a place when the days and
    /// hours are missing.
    var days: [ForecastDay] {
        let days = ForecastDay.days(from: forecast.days?.value ?? [], hours: hours, timeZone: timeZone, now: now)
        if !days.isEmpty { return days }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return [ForecastDay(date: calendar.startOfDay(for: now), forecast: nil)]
    }

    var headline: Headline? { forecast.headline(at: now) }

    func isToday(_ day: ForecastDay) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.isDate(day.date, inSameDayAs: now)
    }

    /// Said once on a screen whose times are not those of the device's clock.
    var localTimeNote: LocalizedStringResource? {
        guard timeZone.secondsFromGMT(for: now) != TimeZone.current.secondsFromGMT(for: now) else { return nil }
        return LocalizedStringResource("Shown in local time", comment: "Above times of a place in another time zone.")
    }
}
