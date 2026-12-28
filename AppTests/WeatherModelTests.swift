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

    /// What the list knows is on the page at once, and then the answer. Nothing of another place, and nothing expired.
    @Test func whatTheListKnowsIsThereAtOnce() async throws {
        let source = ScriptedSource { _ in Answer(after: 0.3) }
        let known = try await ScriptedSource { _ in Answer() }.forecast(at: oslo.coordinate)
        let old = try await ScriptedSource { _ in Answer(lifetime: -1) }.forecast(at: oslo.coordinate)
        let model = model(source)
        model.attend(.front)
        model.show(prague, known: known)
        #expect(model.state == .loading(isSlow: false))
        model.show(oslo, known: known)
        #expect(model.state == .forecast(known))
        #expect(model.warningsCheckedAt == known.warnings.map { _ in known.fetchedAt })
        try await until { model.forecast != nil && model.forecast != known }
        #expect(model.forecast?.place == oslo.coordinate)
        model.show(nil)
        model.show(oslo, known: old)
        #expect(model.state == .loading(isSlow: false))
    }

    /// Nobody looks, so nothing is asked, and still it goes when its time comes.
    @Test func whatTheListKnewLeavesAHiddenWindow() async throws {
        let source = ScriptedSource { _ in Answer() }
        let known = try await ScriptedSource { _ in Answer(lifetime: 0.5) }.forecast(at: prague.coordinate)
        let model = model(source)
        model.show(prague, known: known)
        #expect(model.forecast == known)
        try await until { model.state == .loading(isSlow: false) }
        #expect(await source.asked == 0)
    }

    @Test func aRefreshIsOverWhenTheWindowShowsAnotherPlace() async throws {
        let source = ScriptedSource { [prague] coordinate in
            Answer(after: coordinate == prague.coordinate ? 2 : 0.05)
        }
        let model = model(source)
        let window = WindowState()
        model.attend(.front)
        model.show(prague)
        let refresh = Task { await window.refresh(model) }
        try await until { window.isRefreshing }
        model.show(oslo)
        try await until { !window.isRefreshing }
        #expect(await source.answered < 2)
        #expect(model.place == oslo)
        await refresh.value
    }

    @Test func aRefreshLastsUntilTheAnswer() async throws {
        let source = ScriptedSource { _ in Answer(after: 0.2) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        await model.refresh()
        #expect(model.forecast?.place == prague.coordinate)
        // Without a place there is nothing to wait for.
        model.show(nil)
        await model.refresh()
        #expect(model.state == .noPlace)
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

    /// What is left of an older forecast stays, with the reason, and goes at its own time. That is a reason to
    /// ask at once, however short ago the last try was, and the failure stays until the answer is there.
    @Test(arguments: [Attention.front, .visible])
    func theReasonStandsBesideTheOldForecastUntilThatRunsOut(attention: Attention) async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = try await model(source, afterStoring: Answer(lifetime: 1.5, current: 0.1))
        model.attend(attention)
        model.show(prague)
        try await until { model.trouble == .offline }
        #expect(model.forecast?.hours != nil)
        await source.set { _ in Answer(after: 0.5) }
        try await until { model.error == .offline }
        #expect(model.trouble == nil)
        try await until { await source.asked == 2 }
        #expect(model.error == .offline)
        try await until { model.forecast?.current != nil }
        #expect(await source.asked == 2)
    }

    @Test func aForecastThatRanOutUnseenIsAskedForWhenTheWindowIsSeen() async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = try await model(source, afterStoring: Answer(lifetime: 1.2, current: 0.1))
        model.attend(.visible)
        model.show(prague)
        try await until { model.trouble == .offline }
        model.attend(.hidden)
        await source.set { _ in Answer() }
        try await until { model.error == .offline }
        try await Task.sleep(for: .seconds(0.2))
        #expect(await source.asked == 1)
        model.attend(.visible)
        try await until { model.forecast != nil }
        #expect(await source.asked == 2)
    }

    /// Somebody tried again, and the old forecast runs out before the answer is there.
    @Test func aTryOnItsWayIsNoFailure() async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = try await model(source, afterStoring: Answer(lifetime: 1.5, current: 0.1))
        model.attend(.front)
        model.show(prague)
        try await until { model.trouble == .offline }
        await source.set { _ in Answer(after: 2) }
        model.tryAgain()
        try await until { model.forecast == nil }
        #expect(model.state == .loading(isSlow: false))
        #expect(await source.answered == 1)
        try await until { model.forecast?.current != nil }
        #expect(await source.asked == 2)
    }

    /// The page of the warnings stays open and their room on the page is kept, but only while an answer is awaited.
    /// What has run out itself is gone at once.
    @Test(arguments: [true, false])
    func warningsThatRanOutAreRenewed(isSuccess: Bool) async throws {
        let source = ScriptedSource { _ in Answer(warnings: 0.5) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.forecast?.warnings != nil }
        #expect(!model.isRenewingWarnings)
        await source.set { _ in Answer(after: 0.4, warnings: 60, error: isSuccess ? nil : .offline) }
        blockMainActor(milliseconds: 600)
        // The provider asks for one place at most once a minute, a person may ask at once.
        model.tryAgain()
        #expect(model.forecast?.warnings == nil)
        #expect(model.isRenewingWarnings && model.forecast != nil)
        try await until { !model.isRenewingWarnings }
        #expect((model.forecast?.warnings != nil) == isSuccess)
    }

    @Test func nobodyWaitsForWarningsThatNobodyAskedFor() async throws {
        let source = ScriptedSource { _ in Answer(warnings: 0.4) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.forecast?.warnings != nil }
        model.attend(.hidden)
        try await until { model.forecast?.warnings == nil }
        #expect(!model.isRenewingWarnings)
        #expect(await source.asked == 1)
    }

    /// So that a tap on "Try again" is seen, also without a connection.
    @Test func aTryThatFailsAtOnceIsShownForAMoment() async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.error == .offline }
        let start = ContinuousClock.now
        model.tryAgain()
        #expect(model.state == .loading(isSlow: false))
        try await until { model.error == .offline }
        #expect(ContinuousClock.now - start >= .seconds(0.6))
    }

    @Test func weatherAfterATryIsNotHeldBack() async throws {
        let source = ScriptedSource { _ in Answer(error: .offline) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.error == .offline }
        await source.set { _ in Answer() }
        let start = ContinuousClock.now
        model.tryAgain()
        try await until { model.forecast != nil }
        #expect(ContinuousClock.now - start < .seconds(0.5))
    }

    @Test(arguments: [true, false])
    func theReasonGoesWithTheNextSuccessAndWithThePlace(isSuccess: Bool) async throws {
        let source = ScriptedSource { _ in Answer(current: 0.2) }
        let model = model(source)
        model.attend(.front)
        model.show(prague)
        try await until { model.forecast != nil && model.forecast?.current == nil }
        await source.set { _ in Answer(error: .offline) }
        model.tryAgain()
        try await until { model.trouble == .offline }
        await source.set { _ in Answer() }
        if isSuccess {
            await model.refresh()
            #expect(model.forecast?.current != nil)
        } else {
            model.show(oslo)
        }
        #expect(model.trouble == nil)
    }

    /// With what an earlier run of the app has stored for Prague, whose current weather has expired.
    private func model(_ source: ScriptedSource, afterStoring stored: Answer) async throws -> WeatherModel {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let earlier = ForecastProvider(
            source: ScriptedSource { _ in stored }, store: ForecastStore(directory: directory))
        _ = try await earlier.forecast(at: prague.coordinate)
        try await Task.sleep(for: .seconds(stored.current ?? 0))
        return model(source, directory: directory)
    }

    private func model(
        _ source: ScriptedSource,
        directory: URL = .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
    ) -> WeatherModel {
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
    /// Of the current weather, when it does not last as long as the rest.
    var current: TimeInterval?
    /// Of one official warning.
    var warnings: TimeInterval?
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
        var whole = Forecast.sample(at: place, date: .now, lifetime: answer.lifetime)
        if let lifetime = answer.warnings, let url = URL(string: "https://example.com") {
            let warning = OfficialWarning(
                agency: "Sample", summary: "Sample", region: nil, severity: .minor, detailsURL: url)
            whole = Forecast(
                place: place, fetchedAt: whole.fetchedAt, current: whole.current, hours: whole.hours, days: whole.days,
                warnings: Expiring(
                    WarningReport(coverage: .available, warnings: [warning]),
                    expires: .now.addingTimeInterval(lifetime)))
        }
        guard let current = answer.current else { return whole }
        return Forecast(
            place: place, fetchedAt: whole.fetchedAt,
            current: whole.current.map { Expiring($0.value, expires: .now.addingTimeInterval(current)) },
            hours: whole.hours, days: whole.days, warnings: whole.warnings)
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
