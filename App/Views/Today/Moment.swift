import Foundation
import WeatherFrogKit

/// What every layout shows: the forecast as it stands at one moment.
struct Moment {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let place: Place
    let warningsCheckedAt: Date?
    let credit: CreditModel.Credit
    /// See `WeatherModel`.
    var isRenewingWarnings = false

    var placeName: String { PlaceText.name(place) }

    var hours: [HourForecast] { forecast.hours?.value ?? [] }

    /// For everything that says "Now" under an hour.
    func signedHours(_ format: WeatherFormat) -> [HourForecast] { forecast.signedHours(at: now, format: format) }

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
