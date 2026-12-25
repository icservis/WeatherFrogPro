import Foundation
import Observation
import WeatherFrogKit

/// The weather of this hour for every place in the list.
/// Asks only while a list is on screen, one place after another, each when its hours have expired,
/// which is about once an hour.
@MainActor @Observable
final class PlaceListWeather {
    struct Row: Equatable {
        let temperature: Double
        let symbolName: String
        let condition: WeatherCondition
    }

    /// The soonest a place is asked for again, whatever came of the last time.
    private static let shortestInterval: TimeInterval = 5 * 60
    private static let hourLength: TimeInterval = 60 * 60

    private(set) var rows: [Place.ID: Row] = [:]

    /// Told of every forecast that is fetched for the list.
    @ObservationIgnored var onForecast: ((Forecast, Place) -> Void)?

    @ObservationIgnored private let provider: ForecastProvider
    @ObservationIgnored private let places: PlacesModel
    @ObservationIgnored private let credit: CreditModel
    /// The windows whose list can be seen.
    @ObservationIgnored private var watchers: Set<UUID> = []
    @ObservationIgnored private var hours: [Coordinate: Expiring<[HourForecast]>] = [:]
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

    private func fill() async {
        for place in places.all {
            guard !watchers.isEmpty else { return }
            let coordinate = place.coordinate
            if let held = hours[coordinate], !held.isExpired(at: .now) { continue }
            // What a window has fetched is there for free.
            if let stored = await provider.storedForecast(at: coordinate)?.hours {
                hours[coordinate] = stored
                publish()
                continue
            }
            guard !watchers.isEmpty else { return }
            if let next = nextAsk[coordinate], .now < next { continue }
            credit.load()
            let forecast = try? await provider.forecast(at: coordinate, needing: .hours)
            hours[coordinate] = forecast?.hours
            if let forecast { onForecast?(forecast, place) }
            // Noted for a failure too.
            nextAsk[coordinate] = .now.addingTimeInterval(Self.shortestInterval)
            publish()
        }
    }

    /// Takes out what has expired and works out the rows again. Also while nothing is watched.
    private func publish() {
        let now = Date.now
        hours = hours.filter { !$0.value.isExpired(at: now) }
        var newRows: [Place.ID: Row] = [:]
        var wakes: [Date] = []
        for place in places.all {
            if let held = hours[place.coordinate] {
                wakes.append(held.expires)
                if let hour = held.value.hour(containing: now + AppClock.offset) {
                    newRows[place.id] = Row(
                        temperature: hour.temperature, symbolName: hour.symbolName, condition: hour.condition)
                    wakes.append(hour.date.addingTimeInterval(Self.hourLength))
                }
            } else if !watchers.isEmpty, let next = nextAsk[place.coordinate] {
                wakes.append(next)
            }
        }
        if newRows != rows { rows = newRows }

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
