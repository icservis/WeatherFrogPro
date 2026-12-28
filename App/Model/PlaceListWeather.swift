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
        let isDaylight: Bool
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
    @ObservationIgnored private var hours: [Coordinate: Expiring<[HourForecast]>] = [:]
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
            if let held = hours[coordinate], !held.isExpired(at: .now) { continue }
            // What a window has fetched is there for free.
            if let stored = await provider.storedForecast(at: coordinate)?.hours {
                hours[coordinate] = stored
                publish()
                continue
            }
            guard !watchers.isEmpty else { return }
            if let next = nextAsk[coordinate], Self.waits(until: next, at: .now) { continue }
            credit.load()
            do throws(ForecastError) {
                let answer = try await provider.answer(at: coordinate, needing: .hours)
                hours[coordinate] = answer.forecast.hours
                let noHours = ForecastError.unavailable(detail: "the forecast has no hours")
                // The provider has noted its own.
                if answer.forecast.hours == nil, answer.trouble == nil { noHours.note() }
                failures[coordinate] = answer.trouble ?? noHours
                onForecast?(answer.forecast, place)
            } catch {
                hours[coordinate] = nil
                failures[coordinate] = error
            }
            // Noted for a failure too.
            nextAsk[coordinate] = .now.addingTimeInterval(Self.interval(after: failures[coordinate]))
            publish()
        }
    }

    /// Takes out what has expired and works out the rows again. Also while nothing is watched.
    private func publish() {
        let now = Date.now
        hours = hours.filter { !$0.value.isExpired(at: now) }
        var newRows: [Place.ID: Row] = [:]
        var newStatuses: [Place.ID: Status] = [:]
        var wakes: [Date] = []
        for place in places.all {
            if let held = hours[place.coordinate] {
                wakes.append(held.expires)
                if let hour = held.value.hour(containing: now + AppClock.offset) {
                    newRows[place.id] = Row(
                        temperature: hour.temperature, symbolName: hour.symbolName, condition: hour.condition,
                        isDaylight: hour.isDaylight)
                    wakes.append(hour.date.addingTimeInterval(Self.hourLength))
                }
                // Once these hours have run out, new ones are on their way again.
                failures[place.coordinate] = nil
            } else if !watchers.isEmpty, let next = nextAsk[place.coordinate] {
                wakes.append(next)
            }
            newStatuses[place.id] = if let row = newRows[place.id] {
                .known(row)
            } else if hours[place.coordinate] != nil {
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
