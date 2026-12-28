import Foundation
import Observation
import WeatherFrogKit

/// Whether the frog calls when unpleasant weather comes, and the work behind it.
@MainActor @Observable
final class AlertsModel {
    enum State: Equatable {
        case off, on
        /// The system's question is on screen.
        case asking
        /// Wanted, but notifications are refused in the system's settings.
        case refused
    }

    /// What the model needs of the rest of the app.
    struct Surroundings {
        /// Returns once `place` can be relied on.
        var ready: () async -> Void = {}
        /// The one place that alerts are for.
        var place: () -> Place?
        var name: (Place) -> String
        var format: () -> WeatherFormat
        var forecast: (Coordinate) async throws -> Forecast
        var now: () -> Date = { .now }
    }

    private(set) var state: State
    /// Whether a notification croaks.
    var hasSound: Bool {
        didSet {
            guard hasSound != oldValue else { return }
            defaults.set(!hasSound, forKey: mutedKey)
            // What waits was made with the old sound, and is handed over again.
            Task { await check() }
        }
    }

    @ObservationIgnored private let scheduler: AlertScheduler
    @ObservationIgnored private let refresh: any BackgroundRefresh
    @ObservationIgnored private let surroundings: Surroundings
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let prefix: String
    @ObservationIgnored private var record: AlertRecord
    /// One change to the notifications at a time, each starting from the record the last one left.
    @ObservationIgnored private var work: Task<Void, Never>?
    /// Counts the times everything was taken back, so that work begun before leaves nothing behind.
    @ObservationIgnored private var generation = 0

    private var center: any AlertCenter { scheduler.center }
    private var wantedKey: String { prefix + "alertsOn" }
    private var mutedKey: String { prefix + "alertsMuted" }
    private var recordKey: String { prefix + "alertRecord" }

    /// - Parameter prefix: keeps what a sample build stores apart from the real thing.
    init(
        center: any AlertCenter, refresh: any BackgroundRefresh, surroundings: Surroundings,
        defaults: UserDefaults = .standard, prefix: String = ""
    ) {
        scheduler = AlertScheduler(center: center)
        self.refresh = refresh
        self.surroundings = surroundings
        self.defaults = defaults
        self.prefix = prefix
        state = defaults.bool(forKey: prefix + "alertsOn") ? .on : .off
        hasSound = !defaults.bool(forKey: prefix + "alertsMuted")
        record = defaults.data(forKey: prefix + "alertRecord")
            .flatMap { try? JSONDecoder().decode(AlertRecord.self, from: $0) } ?? AlertRecord()
    }

    /// Which place the alerts are for, to stand under the switch.
    var note: String {
        guard let place = surroundings.place() else {
            return String(localized: "Add a place to get alerts.", comment: "Under the switch for weather alerts.")
        }
        if place.id == Place.hereID {
            return String(
                localized: "For the last place where the app found you. Open the app after you travel.",
                comment: "Under the switch for weather alerts. The app does not look for the device in the background.")
        }
        return String(
            localized: "For \(surroundings.name(place)).",
            comment: "Under the switch for weather alerts. The value is the name of a place.")
    }

    // MARK: The switch

    /// The only thing that brings up the system's question.
    func turnOn() async {
        guard state == .off || state == .refused else { return }
        state = .asking
        let isAllowed = await center.ask()
        // Turned off again while the question was open.
        guard state == .asking else { return }
        state = isAllowed ? .on : .refused
        defaults.set(true, forKey: wantedKey)
        guard isAllowed else { return }
        refresh.askForNext()
        await check()
    }

    func turnOff() {
        state = .off
        defaults.set(false, forKey: wantedKey)
        refresh.stop()
        // What was shown stays known, in case the alerts are turned on again at once.
        record.settle(at: surroundings.now())
        takeBackWaiting()
    }

    private func takeBackWaiting() {
        generation += 1
        center.removeWaiting(record.pending.map(\.id))
        var rest = record
        rest.forgetPending()
        save(rest)
    }

    /// The person may have changed the system's settings while away. Never asks.
    func review() async {
        if await isAllowedAgain() { await check() }
    }

    private func isAllowedAgain() async -> Bool {
        guard state == .on || state == .refused else { return false }
        let permission = await center.permission()
        guard state == .on || state == .refused else { return false }
        switch permission {
        case .allowed:
            if state == .refused {
                state = .on
                refresh.askForNext()
                return true
            }
        case .refused:
            if state == .on {
                state = .refused
                // Also what was due since the last look, because nobody may have seen it.
                takeBackWaiting()
            }
        // Settings that came with a backup to a new device.
        case .notAsked: turnOff()
        }
        return false
    }

    // MARK: Looking at the weather

    /// Before the app goes out of sight, and on the Mac at launch.
    func keepWatching() {
        if state == .on { refresh.askForNext() }
    }

    /// A run in the background. The next one is asked for first, so that a run cut short is not the last.
    func runInBackground(within limit: Duration = BackgroundCheck.limit) async {
        _ = await isAllowedAgain()
        guard state == .on else { return }
        refresh.askForNext()
        await BackgroundCheck.run(within: limit) { await self.check() }
    }

    /// A forecast has arrived in some window or for the list of places.
    func receive(_ forecast: Forecast, for place: Place) {
        guard state == .on, isWanted(place) else { return }
        Task { await update(with: forecast, for: place) }
    }

    /// The provider answers from its store while nothing has expired, and waits by itself after failures.
    func check() async {
        guard state == .on else { return }
        await surroundings.ready()
        guard !Task.isCancelled else { return }
        let place = surroundings.place()
        // What waits for a place that is not the one any more must not come, even without weather for the new one.
        if !record.pending.isEmpty, place.map(record.isAbout) != true {
            record.settle(at: surroundings.now())
            takeBackWaiting()
        }
        guard let place, let forecast = try? await surroundings.forecast(place.coordinate), !Task.isCancelled
        else { return }
        await update(with: forecast, for: place)
    }

    /// The current location keeps its `id` when the person travels.
    private func isWanted(_ place: Place) -> Bool {
        let wanted = surroundings.place()
        return place.id == wanted?.id && place.coordinate == wanted?.coordinate
    }

    private func update(with forecast: Forecast, for place: Place) async {
        let previous = work
        let next = Task {
            await previous?.value
            await apply(forecast, for: place)
        }
        work = next
        await next.value
    }

    private func apply(_ forecast: Forecast, for place: Place) async {
        // The place may have changed while this waited for its turn.
        guard state == .on, isWanted(place) else { return }
        let now = surroundings.now()
        let generation = generation
        let title = surroundings.name(place)
        let format = surroundings.format()
        let timeZone = place.timeZone(startOfDay: forecast.days?.value.first?.date)
        let manner = [title, "\(hasSound)", format.locale.identifier, "\(format.units)", timeZone.identifier]
        let plan = AlertPlan(
            forecast: forecast, place: place.id, now: now, record: record, manner: manner.joined(separator: "|"))
        let refused = await scheduler.apply(
            plan, place: place.id, title: title, format: format, timeZone: timeZone, hasSound: hasSound, now: now)
        guard generation == self.generation else {
            center.removeWaiting(plan.schedule.map(\.id))
            return
        }
        // What was refused is news again for the next forecast.
        var newRecord = plan.record
        newRecord.putBack(refused, from: record)
        save(newRecord)
    }

    private func save(_ newRecord: AlertRecord) {
        record = newRecord
        defaults.set(try? JSONEncoder().encode(newRecord), forKey: recordKey)
    }

    #if DEBUG
    /// For looking at a notification: the next alert, however far ahead, a few seconds from now.
    func sendSample(after delay: TimeInterval = 5) async {
        await surroundings.ready()
        guard state == .on, let place = surroundings.place(),
              let forecast = try? await surroundings.forecast(place.coordinate),
              let alert = WeatherAlert.next(in: forecast, now: surroundings.now())
        else { return }
        let timeZone = place.timeZone(startOfDay: forecast.days?.value.first?.date)
        try? await center.add(AlertMessage(
            id: "sample", title: surroundings.name(place),
            body: alert.text(surroundings.format(), timeZone: timeZone), link: alert.tapLink(at: place.id),
            hasSound: hasSound, delay: delay))
    }
    #endif
}
