import SwiftUI
import WeatherFrogKit

/// What the page in a wide window tells about.
struct PageSubject {
    let weather: WeatherModel
    let credit: CreditModel.Credit
    /// Set while "My location" is chosen and there is no position yet.
    let search: LocationModel?
    let now: Date
    /// None at all is the first start.
    let hasPlaces: Bool

    /// What the sky says without weather, a line for each.
    @MainActor var sentences: [String] { [] }

    @MainActor var moment: Moment? {
        search == nil ? Moment(weather: weather, credit: credit, now: now) : nil
    }

    @MainActor var name: String {
        search == nil ? weather.place.map(PlaceText.name) ?? "WeatherFrog" : String(localized: "My location")
    }

    /// Without weather he sleeps. While it is on its way he looks out for it.
    @MainActor func mood(under backdrop: Backdrop?) -> FrogMood {
        if search == nil, case .failed = weather.state { .asleep } else { backdrop.map(FrogMood.init) ?? .awake }
    }
}

extension Moment {
    /// `nil` while the place has no valid weather.
    @MainActor
    init?(weather: WeatherModel, credit: CreditModel.Credit, now: Date) {
        guard case .forecast(let forecast) = weather.state, let place = weather.place else { return nil }
        self.init(
            forecast: forecast, timeZone: place.timeZone(startOfDay: forecast.days?.value.first?.date), now: now,
            place: place, warningsCheckedAt: weather.warningsCheckedAt, credit: credit)
    }

    /// The sky of now, or of the whole day when nothing is known of now.
    var scenery: Scenery? {
        headline.map { Scenery(condition: $0.condition, temperature: $0.temperature, isDaylight: $0.isDaylight) }
            ?? today.map { Scenery(day: $0) }
    }

    var today: DayForecast? { days.first.flatMap { isToday($0) ? $0.forecast : nil } }

    var range: DayRange? { today.map { DayRange(high: $0.high, low: $0.low) } }

    var hasWarnings: Bool { forecast.warnings?.value.warnings.isEmpty == false }

    func words(_ format: WeatherFormat) -> TodayWords? {
        headline.map {
            TodayWords(forecast: forecast, headline: $0, now: now, timeZone: timeZone, format: format)
        }
    }
}

extension LinearColor {
    /// Reads as white, so what lies behind it is dark.
    var isLight: Bool { 0.2126 * red + 0.7152 * green + 0.0722 * blue > 0.5 }
}
