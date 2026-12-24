import Foundation
import Observation
import WeatherFrogKit

/// What the screen shows. It never holds an expired part of a forecast.
@MainActor @Observable
final class WeatherModel {
    enum State: Equatable {
        case loading
        case forecast(Forecast)
        case failed(ForecastError)
    }

    enum Credit: Equatable {
        /// Real weather whose credit has not arrived. A text credit stands in.
        case unavailable
        /// Made-up weather, which carries nobody's name.
        case none
        case service(WeatherCredit)
    }

    private static let retryInterval: TimeInterval = 60

    private(set) var state = State.loading
    private(set) var credit: Credit
    private(set) var place: Place

    @ObservationIgnored private let provider: ForecastProvider
    @ObservationIgnored private var isActive = true
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var expiryTask: Task<Void, Never>?
    @ObservationIgnored private var creditTask: Task<Void, Never>?
    /// Counts loads, so that a late answer to an earlier one is dropped.
    @ObservationIgnored private var generation = 0

    init(provider: ForecastProvider, place: Place, credit: Credit) {
        self.provider = provider
        self.place = place
        self.credit = credit
    }

    /// The place as the picker sets it.
    var selection: Place {
        get { place }
        set { select(newValue) }
    }

    func start() {
        load()
    }

    private func select(_ newPlace: Place) {
        guard newPlace != place else { return }
        place = newPlace
        // At once, so the old numbers never stand under the new name.
        state = .loading
        load()
    }

    func tryAgain() {
        load(askingNow: true)
    }

    /// The app became active or the computer woke up.
    func becameActive() {
        isActive = true
        load()
    }

    func resignedActive() {
        isActive = false
    }

    private func load(askingNow: Bool = false) {
        loadTask?.cancel()
        expiryTask?.cancel()
        generation += 1
        dropExpired()
        switch state {
        // What stays on screen while asking must still go when its time comes.
        case .forecast(let shown): waitForExpiry(of: shown)
        case .failed: state = .loading
        case .loading: break
        }
        loadCredit()

        let generation = generation
        let place = place
        loadTask = Task { @concurrent [weak self, provider] in
            let result: Result<Forecast, ForecastError>
            if let coordinate = place.coordinate {
                do throws(ForecastError) {
                    result = .success(try await provider.forecast(at: coordinate, askingNow: askingNow))
                } catch {
                    result = .failure(error)
                }
            } else {
                result = .failure(.unavailable(detail: "invalid coordinate"))
            }
            await self?.finish(result, generation: generation)
        }
    }

    /// The provider answers even a cancelled caller, so only the latest load may change the screen.
    private func finish(_ result: Result<Forecast, ForecastError>, generation: Int) {
        guard generation == self.generation else { return }
        switch result {
        case .success(let forecast):
            guard forecast.place == place.coordinate else { return }
            guard let fresh = forecast.unexpired(at: .now) else {
                // Not asked again by itself: an answer that is already old would repeat without end.
                state = .failed(.unavailable(detail: "the forecast had already expired"))
                return
            }
            state = .forecast(fresh)
            waitForExpiry(of: fresh)
        case .failure(let error):
            state = .failed(error)
        }
    }

    private func dropExpired() {
        guard case .forecast(let forecast) = state else { return }
        if let rest = forecast.unexpired(at: .now) {
            state = .forecast(rest)
        } else {
            state = .loading
        }
    }

    private func waitForExpiry(of forecast: Forecast) {
        expiryTask?.cancel()
        guard var wake = forecast.nextExpiry else { return }
        // A part is missing because asking failed. Someone is looking, so do not leave it missing
        // until the next part expires. The provider decides whether the service is really asked.
        if isActive, !forecast.isComplete(at: .now) {
            wake = min(wake, Date.now.addingTimeInterval(Self.retryInterval))
        }
        expiryTask = Task { @concurrent [weak self, wake] in
            try? await Task.sleep(for: .seconds(max(0, wake.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            await self?.expired()
        }
    }

    private func expired() {
        if isActive {
            load()
            return
        }
        // Nobody to ask for, but the old numbers still have to go.
        guard case .forecast(let forecast) = state else { return }
        if let rest = forecast.unexpired(at: .now) {
            state = .forecast(rest)
            waitForExpiry(of: rest)
        } else {
            state = .failed(.unavailable(detail: "the forecast expired"))
        }
    }

    private func loadCredit() {
        guard case .unavailable = credit, creditTask == nil else { return }
        creditTask = Task { @concurrent [weak self, provider] in
            let answer: Credit
            do throws(ForecastError) {
                answer = if let service = try await provider.credit() { .service(service) } else { .none }
            } catch {
                answer = .unavailable
            }
            await self?.received(answer)
        }
    }

    private func received(_ answer: Credit) {
        credit = answer
        creditTask = nil
    }
}
