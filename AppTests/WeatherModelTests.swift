import Foundation
import Testing
import WeatherFrogKit

/// The four rules at the top of `WeatherModel`, with a weather source that does as it is told.
@MainActor
struct WeatherModelTests {
    private let prague = place("Prague", latitude: 50.09, longitude: 14.42)
    private let oslo = place("Oslo", latitude: 59.91, longitude: 10.75)

    @Test func aLateAnswerNeverAppearsUnderAnotherPlace() async throws {
        let source = ScriptedSource { [prague] coordinate in
            Answer(after: coordinate == prague.coordinate ? 0.4 : 0.05)
        }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        model.show(oslo)
        #expect(model.state == .loading(isSlow: false))
        try await until { model.forecast != nil }
        #expect(model.forecast?.place == oslo.coordinate)
        try await until { await source.answered == 2 }
        try await Task.sleep(for: .seconds(0.1))
        #expect(model.forecast?.place == oslo.coordinate)
    }

    @Test func aHiddenWindowAsksOnlyWhenItComesIntoSight() async throws {
        let source = ScriptedSource { _ in Answer() }
        let model = model(source)
        model.show(prague)
        try await Task.sleep(for: .seconds(0.2))
        #expect(await source.asked == 0)
        model.attend(.visible)
        try await until { model.forecast != nil }
        #expect(await source.asked == 1)
    }

    @Test func expiredNumbersLeaveAHiddenWindowWithoutARequest() async throws {
        let source = ScriptedSource { _ in Answer(lifetime: 0.5) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.forecast != nil }
        model.attend(.hidden)
        try await until { model.state == .loading(isSlow: false) }
        try await Task.sleep(for: .seconds(0.2))
        #expect(await source.asked == 1)
    }

    /// The computer slept with the window behind another app, and the news of the wake came
    /// before the timer noticed that the numbers had expired.
    @Test func aVisibleWindowAsksAfterSleepingPastTheExpiry() async throws {
        let source = ScriptedSource { _ in Answer(lifetime: 0.3) }
        let model = model(source)
        model.attend(.visible)
        model.show(prague)
        try await until { model.forecast != nil }
        blockMainActor(milliseconds: 400)
        model.attend(.visible)
        #expect(model.forecast == nil)
        // The provider refuses a second request within a minute, which ends the waiting too.
        try await until { model.state != .loading(isSlow: false) }
    }

    @Test func anAnswerThatHasAlreadyExpiredIsNotAskedForAgainAndAgain() async throws {
        let source = ScriptedSource { _ in Answer(lifetime: -1) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.error != nil }
        try await Task.sleep(for: .seconds(0.5))
        #expect(await source.asked == 1)
    }

    @Test func comingToTheFrontAsksAgainAfterAFailure() async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.error == .offline }
        try await Task.sleep(for: .seconds(0.2))
        #expect(await source.asked == 1)
        await source.set { _ in Answer() }
        model.attend(.hidden)
        model.attend(.front)
        try await until { model.forecast != nil }
        #expect(await source.asked == 2)
    }

    private func model(_ source: ScriptedSource) -> WeatherModel {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let provider = ForecastProvider(source: source, store: ForecastStore(directory: directory))
        return WeatherModel(provider: provider, credit: CreditModel(provider: provider, credit: .none))
    }
}

extension WeatherModel {
    fileprivate var forecast: Forecast? {
        if case .forecast(let forecast) = state { forecast } else { nil }
    }

    fileprivate var error: ForecastError? {
        if case .failed(let error) = state { error } else { nil }
    }
}

private struct Answer {
    var after: TimeInterval = 0
    var lifetime: TimeInterval = 3600
    var error: ForecastError?
}

private actor ScriptedSource: WeatherSource {
    private(set) var asked = 0
    private(set) var answered = 0
    private var script: @Sendable (Coordinate) -> Answer

    init(_ script: @escaping @Sendable (Coordinate) -> Answer) {
        self.script = script
    }

    func set(_ script: @escaping @Sendable (Coordinate) -> Answer) {
        self.script = script
    }

    func forecast(at place: Coordinate) async throws(ForecastError) -> Forecast {
        asked += 1
        let answer = script(place)
        // Keeps going when cancelled, as a real service may.
        try? await Task.sleep(for: .seconds(answer.after))
        answered += 1
        if let error = answer.error { throw error }
        return .sample(at: place, date: .now, lifetime: answer.lifetime)
    }

    func credit() async throws(ForecastError) -> WeatherCredit? { nil }
}

private func place(_ name: String, latitude: Double, longitude: Double) -> Place {
    Place(town: Town(
        id: Int(latitude * 100), name: name, czechName: nil, region: nil, czechRegion: nil, countryCode: "",
        latitude: latitude, longitude: longitude, timeZoneIdentifier: "Europe/Prague", population: 0))!
}

/// Holds up every timer of the model, as sleep does.
@MainActor
private func blockMainActor(milliseconds: UInt32) {
    usleep(milliseconds * 1000)
}

/// Waits for something that happens soon.
@MainActor
private func until(_ isTrue: () async -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let end = ContinuousClock.now + .seconds(5)
    while await !isTrue() {
        try #require(ContinuousClock.now < end, "It never happened", sourceLocation: sourceLocation)
        try await Task.sleep(for: .milliseconds(10))
    }
}
