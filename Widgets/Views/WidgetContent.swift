import Foundation
import WeatherFrogKit

/// What a widget says, ready to be drawn: plain words and numbers for one moment at one place.
struct WidgetContent: Sendable, Hashable {
    enum State: Sendable, Hashable {
        case weather(WidgetWeather)
        /// There is a place but no valid forecast.
        case asleep
        /// No place at all, or the chosen one was deleted, see `isRemoved`.
        case noPlace
    }

    /// An official warning word for word, or our own words in its place.
    struct Warning: Sendable, Hashable {
        var title, severity, agency: String
        /// Not the warning's own words but ours, which only say that there is one.
        var isOurs = false

        /// From the warning word for word down to what is said when it cannot be read whole.
        var wordings: [Warning] {
            [
                self,
                Warning(title: WidgetWords.warning, severity: "", agency: agency, isOurs: true),
                Warning(title: WidgetWords.warning, severity: "", agency: "", isOurs: true),
            ]
        }
    }

    /// Whose weather it is.
    enum Source: Sendable, Hashable {
        case service
        /// Made up. Only builds with sample weather have it.
        case sample
    }

    var state: State
    var place = ""
    /// The weather in a word or two.
    var condition = ""
    var warning: Warning?
    var source = Source.service
    /// When the forecast was made, while it is shown past its expiry.
    var made: MadeTime?
    var placeID: Place.ID?
    /// The chosen place was deleted. Then it is this widget that needs another one, not the app.
    var isRemoved = false

    var weather: WidgetWeather? {
        if case .weather(let weather) = state { weather } else { nil }
    }

    /// Where a tap leads, `nil` for the app as usual.
    var link: URL? { placeID.flatMap { PlaceLink(place: $0).url } }
    var warningLink: URL? { warning == nil ? nil : placeID.flatMap { PlaceLink(place: $0, page: .warnings).url } }

    static let noPlace = WidgetContent(state: .noPlace)
    static let removedPlace = {
        var content = noPlace
        content.isRemoved = true
        return content
    }()

    /// What it asks for while it has no place.
    var request: (title: String, sentence: String) {
        isRemoved ? (WidgetWords.choosePlace, WidgetWords.placeRemoved) : (WidgetWords.findTown, WidgetWords.pickTown)
    }

    init(state: State) {
        self.state = state
    }

    /// The forecast may hold expired parts. They are left out, and with them the weather.
    /// - Parameters:
    ///   - madeAt: when an old forecast was made that is carried on, see `WidgetTimeline.Entry`.
    ///   - timeZone: that of the whole timeline, or the hours would jump when the days expire first.
    init(
        place: Place, forecast: Forecast?, at now: Date, madeAt: Date? = nil, timeZone: TimeZone, source: Source,
        format: WeatherFormat
    ) {
        let weather = forecast.flatMap {
            WidgetWeather(forecast: $0, now: now, timeZone: timeZone, format: format)
        }
        state = weather.map(State.weather) ?? .asleep
        self.place = PlaceText.name(place)
        condition = weather.map { String(localized: $0.condition.name) } ?? ""
        warning = weather?.warning.map {
            Warning(title: $0.summary, severity: String(localized: $0.severity.name), agency: $0.agency)
        }
        self.source = source
        made = weather == nil ? nil : madeAt.map { MadeTime($0, timeZone: timeZone, format: format) }
        placeID = place.id
    }
}

extension WidgetContent {
    /// The whole widget in sentences.
    var spoken: String {
        var parts: [String]
        switch state {
        case .noPlace: parts = [request.title, request.sentence]
        case .asleep: parts = [place, WidgetWords.unavailable]
        case .weather(let weather):
            parts = [place, condition, weather.spokenTemperature] + weather.sentences
            if let high = weather.high, let low = weather.low {
                parts.insert(String(localized: "Low \(low), high \(high)"), at: 3)
            }
            if let warning {
                parts += [WidgetWords.warning, warning.title, warning.severity, warning.agency]
            }
            if let made { parts.append(made.text) }
            parts.append(
                source == .sample ? String(localized: "Sample, not real weather", comment: "Banner of a test build.")
                    // The name of the service, the same in every language.
                    : "Apple Weather")
        }
        // Before anything is known there is no place either.
        return parts.filter { !$0.isEmpty }
            .map { ".!?…".contains($0.last ?? " ") ? $0 : $0 + "." }.joined(separator: " ")
    }
}

/// The words of the widgets that do not come from the weather.
enum WidgetWords {
    static var findTown: String { String(localized: "Find a town") }
    static var pickTown: String { String(localized: "Pick a town, and the frog will tell you its weather.") }
    static var choosePlace: String {
        String(localized: "Choose a place", comment: "On a widget whose place was removed from the app. Short.")
    }
    static var placeRemoved: String {
        String(
            localized: "Its place was removed. Edit the widget to choose another.",
            comment: "On a widget whose place was removed from the app. \"Edit Widget\" is the system's own command.")
    }
    static var unavailable: String { String(localized: "The weather is unavailable right now.") }
    static var noForecast: String {
        String(localized: "No forecast", comment: "On a Lock Screen widget while the frog sleeps. Very short.")
    }
    static var warning: String { String(localized: "Official warning") }
    static var now: String {
        String(localized: "Now", comment: "In place of the time, under the running hour. Very short.")
    }
    static var sample: String {
        String(localized: "Sample", comment: "On the widgets of a test build: this weather is made up. Very short.")
    }
}
