import Foundation
import Observation
import WeatherFrogKit

/// What one window shows. Four rules hold here:
/// no expired number stays on screen, no answer for one place appears under another,
/// nothing is asked while nobody is looking, and no chain of events asks over and over.
@MainActor @Observable
final class WeatherModel {
    enum State: Equatable {
        case noPlace
        /// `isSlow` once there has been no answer for so long that something is probably wrong.
        case loading(isSlow: Bool)
        case forecast(Forecast)
        case failed(ForecastError)
    }

    private static let slowAfter: Duration = .seconds(12)
    /// A try that fails at once would otherwise not be seen.
    private static let leastTry: Duration = .seconds(0.6)

    private(set) var state = State.noPlace
    private(set) var place: Place?
    /// Why there is nothing newer, while an older forecast that is still valid is shown.
    private(set) var trouble: ForecastError?
    /// When warnings were last received for this place. Says something once that part has expired.
    private(set) var warningsCheckedAt: Date?
    /// The warnings shown have just run out, and the answer that may bring them anew is awaited.
    private(set) var isRenewingWarnings = false

    @ObservationIgnored private let provider: ForecastProvider
    @ObservationIgnored private let credit: CreditModel
    @ObservationIgnored private var attention = Attention.hidden
    @ObservationIgnored private var lastAsk: Date?
    /// `nil` when no answer is awaited.
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var expiryTask: Task<Void, Never>?
    @ObservationIgnored private var slowTask: Task<Void, Never>?
    /// Those in `refresh()`. Every way a load can end lets them go.
    @ObservationIgnored private var waiting: [CheckedContinuation<Void, Never>] = []
    /// Counts loads and places, so that a late answer to an earlier one is dropped.
    @ObservationIgnored private var generation = 0

    init(provider: ForecastProvider, credit: CreditModel) {
        self.provider = provider
        self.credit = credit
    }

    /// - Parameter known: what a list says of that place. Its page says the same at once, for the provider's answer,
    ///   even one from the store, comes too late for the first picture of it.
    func show(_ newPlace: Place?, known: Forecast? = nil) {
        let isSame = newPlace?.id == place?.id && newPlace?.coordinate == place?.coordinate
        if newPlace != place { place = newPlace }
        guard !isSame else { return }
        // All at once, so the old numbers never stand under the new name.
        generation += 1
        loadTask?.cancel()
        loadTask = nil
        expiryTask?.cancel()
        stopSlowTimer()
        lastAsk = nil
        isRenewingWarnings = false
        trouble = nil
        let held = known?.place == newPlace?.coordinate ? known?.unexpired(at: .now) : nil
        if let held, held.hours != nil {
            state = .forecast(held)
            warningsCheckedAt = held.warnings == nil ? nil : held.fetchedAt
        } else {
            state = newPlace == nil ? .noPlace : .loading(isSlow: false)
            warningsCheckedAt = nil
        }
        stopWaiting()
        // A window that nobody sees asks when it comes into sight.
        if attention == .hidden { wait() } else { load() }
    }

    /// Also called again with the same value after the computer wakes up.
    func attend(_ newAttention: Attention) {
        attention = newAttention
        guard place != nil else { return }
        switch newAttention {
        // The provider does not ask while nothing has expired.
        case .front: load()
        case .visible: askOrWait()
        case .hidden:
            dropExpired()
            wait()
        }
    }

    /// A person asked.
    func tryAgain() {
        guard place != nil else { return }
        stopSlowTimer()
        if case .loading = state { state = .loading(isSlow: false) }
        load(askingNow: true)
    }

    /// The same, returning when the answer is there, for pull to refresh, or when the window shows another place,
    /// whose weather nobody asked for anew.
    func refresh() async {
        guard place != nil else { return }
        tryAgain()
        await withCheckedContinuation { waiting.append($0) }
    }

    private func stopWaiting() {
        let done = waiting
        waiting = []
        for one in done { one.resume() }
    }

    /// - Parameter quietly: a failure stays on screen until the answer is there, instead of
    ///   changing to the waiting frog and back with every try.
    private func load(askingNow: Bool = false, quietly: Bool = false) {
        guard let place else { return }
        loadTask?.cancel()
        generation += 1
        dropExpired()
        lastAsk = .now
        switch state {
        // What stays on screen while asking must still go when its time comes.
        case .forecast: scheduleWake()
        case .failed where quietly: break
        case .failed, .noPlace: state = .loading(isSlow: false)
        case .loading: break
        }
        startSlowTimer()
        credit.load()

        let generation = generation
        let coordinate = place.coordinate
        loadTask = Task { @concurrent [weak self, provider] in
            let start = ContinuousClock.now
            let result: Result<ForecastAnswer, ForecastError>
            do throws(ForecastError) {
                result = .success(try await provider.answer(at: coordinate, askingNow: askingNow))
            } catch {
                result = .failure(error)
                if askingNow { try? await Task.sleep(until: start + Self.leastTry) }
            }
            await self?.finish(result, generation: generation)
        }
    }

    /// The provider answers even a cancelled caller, so only the latest load may change the screen.
    private func finish(_ result: Result<ForecastAnswer, ForecastError>, generation: Int) {
        guard generation == self.generation else { return }
        defer { stopWaiting() }
        loadTask = nil
        isRenewingWarnings = false
        stopSlowTimer()
        switch result {
        case .success(let answer):
            guard answer.forecast.place == place?.coordinate else { return }
            guard let fresh = answer.forecast.unexpired(at: .now) else {
                if let trouble = answer.trouble { return fail(trouble) }
                let error = ForecastError.unavailable(detail: "the forecast had already expired")
                error.note()
                fail(error)
                return
            }
            state = .forecast(fresh)
            trouble = answer.trouble
            // Not the time of this answer, which may come from the store.
            if fresh.warnings != nil { warningsCheckedAt = fresh.fetchedAt }
            scheduleWake()
        case .failure(let error):
            fail(error)
        }
    }

    private func fail(_ error: ForecastError) {
        state = .failed(error)
        trouble = nil
        // Counted from the failure, or one that took a minute would be followed by the next try at once.
        lastAsk = .now
        scheduleWake()
    }

    /// Every path to the screen after some time has passed goes through here first.
    private func dropExpired() {
        guard case .forecast(let forecast) = state else { return }
        let rest = forecast.unexpired(at: .now)
        if rest?.warnings == nil, forecast.warnings?.value.warnings.isEmpty == false { isRenewingWarnings = true }
        if let rest {
            if rest != forecast { state = .forecast(rest) }
        } else {
            if let trouble, loadTask == nil {
                state = .failed(trouble)
                // That there is nothing left is a new reason to ask, as soon as somebody is looking.
                lastAsk = nil
            } else {
                state = .loading(isSlow: false)
            }
            trouble = nil
        }
    }

    private func askOrWait() {
        dropExpired()
        let isTimeToAsk = switch state {
        case .noPlace: false
        // Nothing to show, and perhaps nobody has asked yet.
        case .loading: attention != .hidden
        case .forecast(let forecast):
            RefreshPolicy.shouldAsk(
                attention: attention, hasHours: forecast.hours != nil, lastAsk: lastAsk, now: .now)
        case .failed(let error):
            retry(after: error).map { $0 <= .now } ?? false
        }
        if isTimeToAsk { load(quietly: true) } else { wait() }
    }

    /// Without asking now.
    private func wait() {
        if loadTask == nil { isRenewingWarnings = false }
        scheduleWake()
    }

    private func retry(after error: ForecastError) -> Date? {
        RefreshPolicy.retry(after: error, attention: attention, failedAt: lastAsk ?? .distantPast)
    }

    /// Runs whoever is looking, because an expired number has to go even from a hidden window.
    private func scheduleWake() {
        expiryTask?.cancel()
        let wake: Date? = switch state {
        case .noPlace, .loading: nil
        case .forecast(let forecast):
            RefreshPolicy.wake(
                attention: attention, nextExpiry: forecast.nextExpiry, isComplete: forecast.isComplete(at: .now),
                lastAsk: lastAsk, now: .now)
        case .failed(let error): retry(after: error)
        }
        guard let wake else { return }
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, wake.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.askOrWait()
        }
    }

    /// One timer for one wait: asking again while already waiting does not start it over.
    private func startSlowTimer() {
        guard state == .loading(isSlow: false), slowTask == nil else { return }
        slowTask = Task { [weak self] in
            try? await Task.sleep(for: Self.slowAfter)
            guard !Task.isCancelled, let self, state == .loading(isSlow: false) else { return }
            // The request keeps running, and a late answer still appears.
            state = .loading(isSlow: true)
        }
    }

    private func stopSlowTimer() {
        slowTask?.cancel()
        slowTask = nil
    }
}
