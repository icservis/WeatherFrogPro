import Foundation
import WeatherFrogKit

/// What a day tells once it is open, before anybody decides where the words stand.
struct DayTale {
    /// Those of the day that are not over.
    let hours: [HourForecast]
    let parts: [DayPart]
    /// "5° colder than Saturday".
    let comparison: String?
    let sun: SunLabels
    /// Without hours nothing else would say how likely rain is.
    let showsChance: Bool

    init(date: Date, day: DayForecast, forecast: Forecast, timeZone: TimeZone, now: Date, format: WeatherFormat) {
        let allHours = forecast.hours?.value ?? []
        hours = DayPart.hours(of: date, in: allHours, timeZone: timeZone, now: now)
        parts = DayPart.parts(of: date, hours: allHours, timeZone: timeZone, now: now)
        comparison = DayComparison(
            day: day, days: forecast.days?.value ?? [], timeZone: timeZone, unit: format.temperatureUnit)?
            .text(format, now: now)
        let arc = SunArc(
            day: LocalDay(date, timeZone: timeZone).interval, place: forecast.place, daylight: Daylight(day.sun))
        sun = SunLabels(day.sun, kind: arc.kind, timeZone: timeZone, locale: format.locale)
        showsChance = hours.isEmpty && !format.showsRain(day.precipitationAmount)
    }
}

extension DayPart {
    /// From here on the chance of rain or snow is worth a word. Below it a part counts as dry.
    var showsChance: Bool { precipitationChance >= 0.3 }
}
