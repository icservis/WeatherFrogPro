import Foundation

/// How much of a forecast the caller has a use for.
public enum ForecastNeed: Sendable, Hashable {
    /// Any expired part is a reason to ask.
    case everything
    /// A stored forecast whose hours have not expired is enough.
    case hours
    /// The hours have to be still valid at the given time, or a new forecast is asked for before the old
    /// one has run out.
    case hoursValid(at: Date)

    /// Whether a forecast without expired parts is enough without asking. `everything` is judged by the load.
    fileprivate func isMet(by stored: Forecast) -> Bool {
        switch self {
        case .everything: false
        case .hours: stored.hours != nil
        case .hoursValid(let date): stored.hasHours(at: date)
        }
    }
}

extension Forecast {
    /// Whether the hours have not expired by then.
    public func hasHours(at date: Date) -> Bool { hours.map { !$0.isExpired(at: date) } ?? false }
}

/// A forecast, and why it is not newer.
public struct ForecastAnswer: Sendable, Hashable {
    public let forecast: Forecast
    /// Set when asking failed or had to be put off after a failure, and the forecast is what was left.
    public let trouble: ForecastError?

    public init(forecast: Forecast, trouble: ForecastError? = nil) {
        self.forecast = forecast
        self.trouble = trouble
    }
}

/// The one place the app, widgets and alerts ask for weather.
public actor ForecastProvider {
    /// A part may arrive already expired, which must not turn into a stream of calls.
    private static let minimumInterval: TimeInterval = 60
    private static let firstPause: TimeInterval = 60
    private static let longestPause: TimeInterval = 30 * 60

    private typealias Load = Task<Result<ForecastAnswer, ForecastError>, Never>
    private typealias CreditLoad = Task<Result<WeatherCredit?, ForecastError>, Never>

    private let source: any WeatherSource
    private let store: ForecastStore
    private let now: @Sendable () -> Date
    private let onNew: (@Sendable (Coordinate) -> Void)?

    private var loads: [Coordinate: (task: Load, callers: Int)] = [:]
    private var lastSuccess: [Coordinate: Date] = [:]
    /// What went wrong the last time a place was asked for, until it answers again.
    private var troubles: [Coordinate: ForecastError] = [:]
    /// A refusal or fault is rarely about one place, so the pause covers all of them.
    private var failures = 0
    private var pause: (until: Date, error: ForecastError)?

    /// The outer optional is "not asked yet", the inner one "there is no credit".
    private var knownCredit: WeatherCredit??
    private var creditLoad: (task: CreditLoad, callers: Int)?

    /// - Parameter onNew: told of a place whose new forecast has just come from the source and been stored.
    public init(
        source: any WeatherSource,
        store: ForecastStore,
        now: @escaping @Sendable () -> Date = { Date() },
        onNew: (@Sendable (Coordinate) -> Void)? = nil
    ) {
        self.source = source
        self.store = store
        self.now = now
        self.onNew = onNew
    }

    /// The unexpired forecast for a place, from the store or freshly fetched.
    /// - Parameter askingNow: a person asked, so the pause after a failure does not apply.
    public func forecast(
        at place: Coordinate, askingNow: Bool = false, needing: ForecastNeed = .everything
    ) async throws(ForecastError) -> Forecast {
        try await answer(at: place, askingNow: askingNow, needing: needing).forecast
    }

    /// The same, with the reason when there is nothing newer.
    public func answer(
        at place: Coordinate, askingNow: Bool = false, needing: ForecastNeed = .everything
    ) async throws(ForecastError) -> ForecastAnswer {
        if needing != .everything, let stored = await storedForecast(at: place), needing.isMet(by: stored) {
            return ForecastAnswer(forecast: stored)
        }
        if case .hoursValid = needing, let running = loads[place]?.task {
            // It may have been started by a caller who is content with the old forecast.
            loads[place]?.callers += 1
            let answer = try await running.value.get()
            if needing.isMet(by: answer.forecast) { return answer }
        }
        // No `await` between looking for a running load and starting one, or two callers could both start.
        let task: Load
        if let running = loads[place] {
            loads[place]?.callers += 1
            task = running.task
        } else if !askingNow, let reason = reasonToWait(for: place) {
            guard let stored = await store.forecast(for: place, at: now()) else { throw reason }
            return ForecastAnswer(forecast: stored, trouble: trouble(of: stored, waitingFor: reason))
        } else {
            // Its own task, so a cancelled caller does not cancel it for the others.
            task = Load {
                let result = await self.load(place, needing: needing)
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

    /// Whether the service answered for this place a moment ago. Tells a new forecast, however short its life,
    /// from the rest that is given back when asking has failed.
    public func hasJustAnswered(at place: Coordinate) -> Bool {
        lastSuccess[place].map { now().timeIntervalSince($0) < Self.minimumInterval } ?? false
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
        if let pause, now() < pause.until { return pause.error }
        if hasJustAnswered(at: place) {
            return .unavailable(detail: String(
                localized: "Nothing unexpired is stored and this place was asked under a minute ago", bundle: #bundle,
                comment: "Technical detail under an error message."))
        }
        return nil
    }

    /// That a place answered a moment ago is a reason to wait, but no trouble.
    private func trouble(of stored: Forecast, waitingFor reason: ForecastError) -> ForecastError? {
        if stored.isComplete(at: now()) { return nil }
        return hasJustAnswered(at: stored.place) ? troubles[stored.place] : reason
    }

    private func load(_ place: Coordinate, needing: ForecastNeed) async -> Result<ForecastAnswer, ForecastError> {
        // What is complete now may still run out too soon for this caller.
        let hasToLast = if case .hoursValid = needing { true } else { false }
        if let stored = await store.forecast(for: place, at: now()), stored.isComplete(at: now()),
           !hasToLast || needing.isMet(by: stored) {
            return .success(ForecastAnswer(forecast: stored))
        }

        let failuresBefore = failures
        do throws(ForecastError) {
            let fresh = try await source.forecast(at: place)
            let date = now()
            lastSuccess[place] = date
            troubles[place] = nil
            failures = 0
            pause = nil
            guard let rest = fresh.unexpired(at: date) else {
                return await leftovers(of: place, or: .unavailable(detail: String(
                    localized: "The forecast had already expired when it arrived", bundle: #bundle,
                    comment: "Technical detail under an error message.")))
            }
            await store.save(rest, at: date)
            onNew?(place)
            return .success(ForecastAnswer(forecast: rest))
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
    private func leftovers(
        of place: Coordinate, or error: ForecastError
    ) async -> Result<ForecastAnswer, ForecastError> {
        if error != .cancelled { troubles[place] = error }
        if let stored = await store.forecast(for: place, at: now()) {
            // That a caller went away says nothing about the service.
            return .success(ForecastAnswer(forecast: stored, trouble: error == .cancelled ? nil : error))
        }
        return .failure(error)
    }
}
