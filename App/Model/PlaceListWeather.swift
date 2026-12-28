import Foundation
import Observation
import WeatherFrogKit

/// The weather of now for every place in the list, the same that its page tells.
/// Asks only while a list is on screen, one place after another, each when its hours have expired,
/// which is about once an hour.
@MainActor @Observable
final class PlaceListWeather {
    struct Row: Equatable {
        let temperature: Double
        let symbolName: String
        let condition: WeatherCondition
        let isDaylight: Bool
        /// What all of it comes from, and for which moment.
        var forecast: Forecast?
        var moment = Date.distantPast

        /// The sky of the place's page at that moment.
        func sky(_ format: WeatherFormat) -> SkyWeather? {
            // The time zone is only for a day of whose hours nothing is known.
            forecast?.skyWeather(at: moment, timeZone: .gmt, format: format)
                .map { SkyHand.asked?.applied(to: $0) ?? $0 }
        }
    }

    /// How it stands with the weather of a place.
    enum Status: Equatable {
        case known(Row)
        /// Asked for now, or as soon as a list is on screen.
        case onItsWay
        case failed(ForecastError)
    }

    /// The soonest a place is asked for again, unless there was no network.
    private static let shortestInterval: TimeInterval = 5 * 60
    private static let hourLength: TimeInterval = 60 * 60
    private static let noHour = ForecastError.unavailable(detail: "the forecast has no hour for now")

    private(set) var rows: [Place.ID: Row] = [:]
    /// One for every place in the list.
    private(set) var statuses: [Place.ID: Status] = [:]

    /// Told of every forecast that is fetched for the list.
    @ObservationIgnored var onForecast: ((Forecast, Place) -> Void)?

    @ObservationIgnored private let provider: ForecastProvider
    @ObservationIgnored private let places: PlacesModel
    @ObservationIgnored private let credit: CreditModel
    /// The windows whose list can be seen.
    @ObservationIgnored private var watchers: Set<UUID> = []
    @ObservationIgnored private var forecasts: [Coordinate: Forecast] = [:]
    /// What came of the last try, for places without hours.
    @ObservationIgnored private var failures: [Coordinate: ForecastError] = [:]
    @ObservationIgnored private var nextAsk: [Coordinate: Date] = [:]
    @ObservationIgnored private var askTask: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var isStale = false

    init(provider: ForecastProvider, places: PlacesModel, credit: CreditModel) {
        self.provider = provider
        self.places = places
        self.credit = credit
    }

    func watch(_ window: UUID, _ isWatching: Bool) {
        if isWatching { watchers.insert(window) } else { watchers.remove(window) }
        refresh()
    }

    /// Call when the places, the stored weather or the time may have changed.
    func refresh() {
        publish()
        guard !watchers.isEmpty else { return }
        isStale = true
        guard askTask == nil else { return }
        askTask = Task {
            while isStale {
                isStale = false
                await fill()
            }
            askTask = nil
            publish()
        }
    }

    /// What the row of a place comes from, for its page.
    func forecast(for place: Place) -> Forecast? { forecasts[place.coordinate] }

    /// Without a network nothing reaches the service, so that is tried again as soon as on the page of a place.
    static func interval(after error: ForecastError?) -> TimeInterval {
        error == .offline ? RefreshPolicy.retryInterval : shortestInterval
    }

    /// A time further ahead than that was noted before the clock was put back.
    static func waits(until next: Date, at now: Date) -> Bool {
        now < next && next.timeIntervalSince(now) <= shortestInterval
    }

    private func fill() async {
        for place in places.all {
            guard !watchers.isEmpty else { return }
            let coordinate = place.coordinate
            // What a window has fetched is there for free, and newer than what is held.
            if let stored = await provider.storedForecast(at: coordinate), stored.hours != nil {
                if stored != forecasts[coordinate] {
                    forecasts[coordinate] = stored
                    publish()
                }
                continue
            }
            if let held = forecasts[coordinate]?.hours, !held.isExpired(at: .now) { continue }
            guard !watchers.isEmpty else { return }
            if let next = nextAsk[coordinate], Self.waits(until: next, at: .now) { continue }
            credit.load()
            do throws(ForecastError) {
                let answer = try await provider.answer(at: coordinate, needing: .hours)
                forecasts[coordinate] = answer.forecast.hours == nil ? nil : answer.forecast
                let noHours = ForecastError.unavailable(detail: "the forecast has no hours")
                // The provider has noted its own.
                if answer.forecast.hours == nil, answer.trouble == nil { noHours.note() }
                failures[coordinate] = answer.trouble ?? noHours
                onForecast?(answer.forecast, place)
            } catch {
                forecasts[coordinate] = nil
                failures[coordinate] = error
            }
            // Noted for a failure too.
            nextAsk[coordinate] = .now.addingTimeInterval(Self.interval(after: failures[coordinate]))
            publish()
        }
    }

    /// The sun stands still for so long, or every look at the list would be another one.
    /// - Parameter end: when what was measured runs out. After it the sky is no longer that one either, for the words
    ///   are not.
    static func quarter(_ moment: Date, after end: Date?) -> Date {
        let length = hourLength / 4
        let quarters = (moment.timeIntervalSinceReferenceDate / length).rounded(.down)
        let quarter = Date(timeIntervalSinceReferenceDate: quarters * length)
        return end.map { $0 <= moment ? max(quarter, $0) : quarter } ?? quarter
    }

    /// Takes out what has expired and works out the rows again. Also while nothing is watched.
    private func publish() {
        let now = Date.now
        forecasts = forecasts.filter { $0.value.hours?.isExpired(at: now) == false }
        var newRows: [Place.ID: Row] = [:]
        var newStatuses: [Place.ID: Status] = [:]
        var wakes: [Date] = []
        for place in places.all {
            if let held = forecasts[place.coordinate], let hours = held.hours {
                wakes += [hours.expires, held.current?.expires].compactMap(\.self)
                let moment = now + AppClock.offset
                if let hour = hours.value.hour(containing: moment), let headline = held.headline(at: moment) {
                    newRows[place.id] = Row(
                        temperature: headline.temperature, symbolName: headline.symbolName,
                        condition: headline.condition, isDaylight: headline.isDaylight, forecast: held,
                        moment: Self.quarter(moment, after: held.current?.expires))
                    wakes.append(hour.date.addingTimeInterval(Self.hourLength))
                }
                // Once these hours have run out, new ones are on their way again.
                failures[place.coordinate] = nil
            } else if !watchers.isEmpty, let next = nextAsk[place.coordinate] {
                wakes.append(next)
            }
            newStatuses[place.id] = if let row = newRows[place.id] {
                .known(row)
            } else if forecasts[place.coordinate] != nil {
                .failed(Self.noHour)
            } else {
                failures[place.coordinate].map(Status.failed) ?? .onItsWay
            }
        }
        if newRows != rows { rows = newRows }
        let noHour = Status.failed(Self.noHour)
        // Once, not with every look at the list.
        if newStatuses.contains(where: { $1 == noHour && statuses[$0] != noHour }) { Self.noHour.note() }
        if newStatuses != statuses { statuses = newStatuses }

        timer?.cancel()
        // Only times still to come, so the timer cannot spin.
        guard let wake = wakes.filter({ $0 > now }).min() else { return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wake.timeIntervalSince(now)))
            guard !Task.isCancelled else { return }
            self?.refresh()
        }
    }
}
