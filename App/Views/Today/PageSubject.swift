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

    @MainActor var moment: Moment? {
        search == nil ? Moment(weather: weather, credit: credit, now: now) : nil
    }

    /// The place as the list knows it.
    @MainActor var placeID: Place.ID? { search == nil ? weather.place?.id : Place.hereID }

    /// The first start is about no place.
    @MainActor var name: String? {
        guard search != nil else { return weather.place.map(PlaceText.name) }
        return hasPlaces ? String(localized: "My location") : nil
    }

    /// What is told without weather, see `PageScene`.
    @MainActor func scene(isQuiet: Bool, before: PageSky?) -> PageScene {
        if let search { return PageScene(StartScene(isLocating: search.isLocating, problem: search.problem)) }
        return PageScene(weather.state, isQuiet: isQuiet, before: before)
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
        let timeZone = place.timeZone(startOfDay: forecast.days?.value.first?.date)
        self.init(
            forecast: forecast.holdingHeadline(at: now, timeZone: timeZone), timeZone: timeZone, now: now,
            place: place, warningsCheckedAt: weather.warningsCheckedAt, credit: credit,
            isRenewingWarnings: weather.isRenewingWarnings)
    }

    /// The sky of now, or of the whole day when nothing is known of now.
    func skyWeather(_ format: WeatherFormat) -> SkyWeather? {
        let weather = forecast.skyWeather(at: now, timeZone: timeZone, format: format)
        return weather.map { SkyHand.asked?.applied(to: $0) ?? $0 }
    }

    func scenery(_ format: WeatherFormat) -> Scenery? { skyWeather(format).map(Scenery.init) }

    var today: DayForecast? { days.first.flatMap { isToday($0) ? $0.forecast : nil } }

    var range: DayRange? { today.map { DayRange(high: $0.high, low: $0.low) } }

    /// What VoiceOver says when the weather is there at last.
    func spokenArrival(_ format: WeatherFormat) -> String {
        Spoken.arrival(
            place: placeName, condition: headline.map { String(localized: $0.condition.name) },
            temperature: headline.map { format.spokenTemperature($0.temperature) })
    }

    /// Also while the room of those that ran out is kept for new ones.
    var hasWarnings: Bool { isRenewingWarnings || forecast.warnings?.value.warnings.isEmpty == false }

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
