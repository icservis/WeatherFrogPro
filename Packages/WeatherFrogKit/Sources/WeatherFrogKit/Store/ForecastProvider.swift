import Foundation

/// How much of a forecast the caller has a use for.
public enum ForecastNeed: Sendable {
    /// Any expired part is a reason to ask.
    case everything
    /// A stored forecast whose hours have not expired is enough.
    case hours
}

/// The one place the app, widgets and alerts ask for weather.
public actor ForecastProvider {
    /// A part may arrive already expired, which must not turn into a stream of calls.
    private static let minimumInterval: TimeInterval = 60
    private static let firstPause: TimeInterval = 60
    private static let longestPause: TimeInterval = 30 * 60

    private typealias Load = Task<Result<Forecast, ForecastError>, Never>
    private typealias CreditLoad = Task<Result<WeatherCredit?, ForecastError>, Never>

    private let source: any WeatherSource
    private let store: ForecastStore
    private let now: @Sendable () -> Date

    private var loads: [Coordinate: (task: Load, callers: Int)] = [:]
    private var lastSuccess: [Coordinate: Date] = [:]
    /// A refusal or fault is rarely about one place, so the pause covers all of them.
    private var failures = 0
    private var pause: (until: Date, error: ForecastError)?

    /// The outer optional is "not asked yet", the inner one "there is no credit".
    private var knownCredit: WeatherCredit??
    private var creditLoad: (task: CreditLoad, callers: Int)?

    public init(
        source: any WeatherSource,
        store: ForecastStore,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.source = source
        self.store = store
        self.now = now
    }

    /// The unexpired forecast for a place, from the store or freshly fetched.
    /// - Parameter askingNow: a person asked, so the pause after a failure does not apply.
    public func forecast(
        at place: Coordinate, askingNow: Bool = false, needing: ForecastNeed = .everything
    ) async throws(ForecastError) -> Forecast {
        if needing == .hours, let stored = await storedForecast(at: place), stored.hours != nil {
            return stored
        }
        // No `await` between looking for a running load and starting one, or two callers could both start.
        let task: Load
        if let running = loads[place] {
            loads[place]?.callers += 1
            task = running.task
        } else if !askingNow, let reason = reasonToWait(for: place) {
            guard let stored = await store.forecast(for: place, at: now()) else { throw reason }
            return stored
        } else {
            // Its own task, so a cancelled caller does not cancel it for the others.
            task = Load {
                let result = await self.load(place)
                self.loads[place] = nil
                return result
            }
            loads[place] = (task, 1)
        }
        return try await task.value.get()
    }

    /// The unexpired parts already stored for a place. Never asks the service.
    public func storedForecast(at place: Coordinate) async -> Forecast? {
        await store.forecast(for: place, at: now())
    }

    /// The credit to show with the weather, or `nil` for made-up weather.
    public func credit() async throws(ForecastError) -> WeatherCredit? {
        if let knownCredit { return knownCredit }
        if let running = creditLoad {
            creditLoad?.callers += 1
            return try await running.task.value.get()
        }
        let task = CreditLoad {
            let result: Result<WeatherCredit?, ForecastError>
            do throws(ForecastError) {
                let credit = try await self.source.credit()
                self.knownCredit = .some(credit)
                result = .success(credit)
            } catch {
                result = .failure(error)
            }
            self.creditLoad = nil
            return result
        }
        creditLoad = (task, 1)
        return try await task.value.get()
    }

    /// How many callers are waiting for the running load. For tests.
    func callers(waitingFor place: Coordinate) -> Int {
        loads[place]?.callers ?? 0
    }

    /// The same for the credit.
    func callersWaitingForCredit() -> Int {
        creditLoad?.callers ?? 0
    }

    /// Why the source should be left alone for now, as the error to give when nothing is stored.
    private func reasonToWait(for place: Coordinate) -> ForecastError? {
        let date = now()
        if let pause, date < pause.until { return pause.error }
        if let last = lastSuccess[place], date.timeIntervalSince(last) < Self.minimumInterval {
            return .unavailable(detail: String(
                localized: "Nothing unexpired is stored and this place was asked under a minute ago", bundle: #bundle,
                comment: "Technical detail under an error message."))
        }
        return nil
    }

    private func load(_ place: Coordinate) async -> Result<Forecast, ForecastError> {
        if let stored = await store.forecast(for: place, at: now()), stored.isComplete(at: now()) {
            return .success(stored)
        }

        let failuresBefore = failures
        do throws(ForecastError) {
            let fresh = try await source.forecast(at: place)
            let date = now()
            lastSuccess[place] = date
            failures = 0
            pause = nil
            guard let rest = fresh.unexpired(at: date) else {
                return await leftovers(of: place, or: .unavailable(detail: String(
                    localized: "The forecast had already expired when it arrived", bundle: #bundle,
                    comment: "Technical detail under an error message.")))
            }
            await store.save(rest, at: date)
            return .success(rest)
        } catch {
            // Requests that fail side by side count once, not once each.
            if error != .offline, error != .cancelled, failures == failuresBefore {
                failures += 1
                let doubled = Self.firstPause * Double(1 << min(failures - 1, 10))
                pause = (now().addingTimeInterval(min(doubled, Self.longestPause)), error)
            }
            return await leftovers(of: place, or: error)
        }
    }

    /// Whatever has not expired yet is better than an error.
    private func leftovers(of place: Coordinate, or error: ForecastError) async -> Result<Forecast, ForecastError> {
        if let stored = await store.forecast(for: place, at: now()) {
            return .success(stored)
        }
        return .failure(error)
    }
}
