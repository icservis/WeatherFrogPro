import Foundation
@testable import WeatherFrogKit

/// Answers with made-up weather, or with whatever error is set, and can hold its answers back.
actor FakeSource: WeatherSource {
    private let clock: TestClock
    private var failure: ForecastError?
    private var failsOnce = false
    private var lifetime: TimeInterval = 60 * 60
    private var isHeld = false
    private var held: [CheckedContinuation<Void, Never>] = []

    private(set) var places: [Coordinate] = []
    private(set) var creditCalls = 0
    var calls: Int { places.count }

    init(clock: TestClock) {
        self.clock = clock
    }

    func fail(with error: ForecastError?, once: Bool = false) {
        failure = error
        failsOnce = once
    }
    /// Zero or less gives an answer that has already expired.
    func setLifetime(_ seconds: TimeInterval) { lifetime = seconds }
    func hold() { isHeld = true }

    func release() {
        isHeld = false
        held.forEach { $0.resume() }
        held = []
    }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        places.append(place)
        await waitWhileHeld()
        if let failure {
            if failsOnce { self.failure = nil }
            throw failure
        }
        return .sample(at: place, date: clock.now, lifetime: lifetime)
    }

    func credit() async throws(ForecastError) -> WeatherCredit? {
        creditCalls += 1
        await waitWhileHeld()
        if let failure { throw failure }
        return .example
    }

    private func waitWhileHeld() async {
        if isHeld { await withCheckedContinuation { held.append($0) } }
    }
}

extension WeatherCredit {
    static var example: WeatherCredit {
        let url = URL(filePath: "/example")
        return WeatherCredit(serviceName: "Example", markOnLightURL: url, markOnDarkURL: url, legalPageURL: url)
    }
}
