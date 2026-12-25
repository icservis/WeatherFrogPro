import Foundation
import Testing
@testable import WeatherFrogKit

/// A provider wired to a fake source, a test clock and a fresh temporary store.
private struct Harness {
    let directory = temporaryDirectory()
    let clock = TestClock()
    let source: FakeSource
    let store: ForecastStore
    let provider: ForecastProvider

    init() {
        source = FakeSource(clock: clock)
        store = ForecastStore(directory: directory)
        provider = ForecastProvider(source: source, store: store, now: { [clock] in clock.now })
    }

    func remove() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Starts callers while the source is held, and waits until all have joined the load.
    func start(_ count: Int, at place: Coordinate) async throws -> [Task<Forecast, any Error>] {
        await source.hold()
        var tasks: [Task<Forecast, any Error>] = []
        for index in 1...count {
            tasks.append(Task { try await provider.forecast(at: place) })
            while await provider.callers(waitingFor: place) < index {
                // Lets the time limit end the test if the callers never join.
                try Task.checkCancellation()
                await Task.yield()
            }
        }
        return tasks
    }
}

@Suite struct ForecastProviderTests {
    private let broken = ForecastError.unavailable(detail: "Broken 1")

    @Test func completeStoreMeansNoCall() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let saved = forecast(at: try Places.prague(), date: harness.clock.now)
        await harness.store.save(saved, at: harness.clock.now)

        #expect(try await harness.provider.forecast(at: saved.place) == saved)
        #expect(try await harness.provider.forecast(at: saved.place, askingNow: true) == saved)
        #expect(await harness.source.calls == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func simultaneousCallersShareOneCall() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let tasks = try await harness.start(5, at: try Places.prague())
        await harness.source.release()

        for task in tasks {
            #expect(try await task.value.isComplete(at: harness.clock.now))
        }
        #expect(await harness.source.calls == 1)
        #expect(await harness.provider.callers(waitingFor: try Places.prague()) == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func aCancelledCallerDoesNotCancelTheOthers() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let tasks = try await harness.start(3, at: try Places.prague())
        tasks[0].cancel()
        await harness.source.release()

        for task in tasks.dropFirst() {
            #expect(try await task.value.isComplete(at: harness.clock.now))
        }
        _ = await tasks[0].result
        #expect(await harness.source.calls == 1)
    }

    @Test func anExpiredPartTriggersOneCall() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now, current: 60), at: harness.clock.now)
        harness.clock.advance(by: 60)

        #expect(try await harness.provider.forecast(at: place).current != nil)
        #expect(try await harness.provider.forecast(at: place).current != nil)
        #expect(await harness.source.calls == 1)
    }

    @Test func unexpiredHoursAreEnoughForACallerThatNeedsOnlyThem() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now, current: 60), at: harness.clock.now)
        harness.clock.advance(by: 60)

        let answer = try await harness.provider.forecast(at: place, needing: .hours)
        #expect(answer.current == nil && answer.hours != nil)
        #expect(await harness.source.calls == 0)
        #expect(try await harness.provider.forecast(at: place).current != nil)
        #expect(await harness.source.calls == 1)
    }

    @Test func expiredHoursAreAskedFor() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now, hours: 60), at: harness.clock.now)
        harness.clock.advance(by: 60)

        #expect(try await harness.provider.forecast(at: place, needing: .hours).hours != nil)
        #expect(await harness.source.calls == 1)
    }

    /// Widgets ask before the old forecast has run out, or they would get it again every time.
    @Test(arguments: [(600.0, 1), (3600.0, 0)])
    func hoursThatRunOutTooSoonAreAskedForOnce(lifetime: TimeInterval, calls: Int) async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        let saved = forecast(
            at: place, date: harness.clock.now, current: lifetime, hours: lifetime, days: lifetime, warnings: lifetime)
        await harness.store.save(saved, at: harness.clock.now)

        let needed = ForecastNeed.hoursValid(at: harness.clock.now.addingTimeInterval(900))
        for _ in 0..<2 {
            let answer = try await harness.provider.forecast(at: place, needing: needed)
            #expect(answer.hasHours(at: harness.clock.now.addingTimeInterval(900)))
        }
        #expect(await harness.source.calls == calls)
    }

    @Test(arguments: [ForecastError.offline, .unavailable(detail: "Broken 1")])
    func whenAskingEarlyFailsTheRestIsReturned(error: ForecastError) async throws {
        let harness = Harness()
        defer { harness.remove() }
        let saved = forecast(at: try Places.prague(), date: harness.clock.now, hours: 600)
        await harness.store.save(saved, at: harness.clock.now)
        await harness.source.fail(with: error)

        let needed = ForecastNeed.hoursValid(at: harness.clock.now.addingTimeInterval(900))
        #expect(try await harness.provider.forecast(at: saved.place, needing: needed) == saved)
        #expect(await harness.source.calls == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aRunningLoadIsSharedWhenItsAnswerLastsLongEnough() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        let others = try await harness.start(1, at: place)
        let needed = ForecastNeed.hoursValid(at: harness.clock.now.addingTimeInterval(900))
        let widget = Task { try await harness.provider.forecast(at: place, needing: needed) }
        while await harness.provider.callers(waitingFor: place) < 2 {
            try Task.checkCancellation()
            await Task.yield()
        }
        await harness.source.release()

        #expect(try await widget.value == (try await others[0].value))
        #expect(await harness.source.calls == 1)
    }

    /// The load was started by someone who is content with the rest of the old forecast. The widget is not.
    @Test(.timeLimit(.minutes(1)))
    func aRunningLoadWhoseAnswerRunsOutTooSoonIsFollowedByAnother() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        let saved = forecast(at: place, date: harness.clock.now, current: -60, hours: 600)
        await harness.store.save(saved, at: harness.clock.now)
        await harness.source.fail(with: .offline, once: true)
        let others = try await harness.start(1, at: place)
        let date = harness.clock.now.addingTimeInterval(900)
        let widget = Task { try await harness.provider.forecast(at: place, needing: .hoursValid(at: date)) }
        while await harness.provider.callers(waitingFor: place) < 2 {
            try Task.checkCancellation()
            await Task.yield()
        }
        await harness.source.release()

        #expect(try await !others[0].value.hasHours(at: date))
        #expect(try await widget.value.hasHours(at: date))
        #expect(await harness.source.calls == 2)
    }

    @Test func anAnswerIsNewsForAMinute() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        #expect(await !harness.provider.hasJustAnswered(at: place))
        _ = try await harness.provider.forecast(at: place)
        #expect(await harness.provider.hasJustAnswered(at: place))
        #expect(await !harness.provider.hasJustAnswered(at: try Places.oslo()))
        harness.clock.advance(by: 60)
        #expect(await !harness.provider.hasJustAnswered(at: place))
    }

    @Test func lookingIntoTheStoreNeverAsks() async throws {
        let harness = Harness()
        defer { harness.remove() }
        #expect(await harness.provider.storedForecast(at: try Places.prague()) == nil)
        #expect(await harness.source.calls == 0)
    }

    @Test func failureReturnsTheUnexpiredLeftovers() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now, current: 60), at: harness.clock.now)
        harness.clock.advance(by: 60)
        await harness.source.fail(with: broken)

        let first = try await harness.provider.forecast(at: place)
        let duringThePause = try await harness.provider.forecast(at: place)

        #expect(first.current == nil)
        #expect(first.hours != nil)
        #expect(duringThePause == first)
        #expect(await harness.source.calls == 1)
    }

    @Test func failureWithNothingLeftThrows() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now), at: harness.clock.now)
        harness.clock.advance(by: 3600)
        await harness.source.fail(with: broken)

        await #expect(throws: broken) { try await harness.provider.forecast(at: place) }
    }

    @Test func thePauseDoublesUpToHalfAnHourAndCoversEveryPlace() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let prague = try Places.prague(), oslo = try Places.oslo()
        await harness.source.fail(with: broken)
        await #expect(throws: broken) { try await harness.provider.forecast(at: prague) }

        var calls = 1
        for minutes in [1.0, 2, 4, 8, 16, 30, 30] {
            harness.clock.advance(by: minutes * 60 - 1)
            await #expect(throws: broken) { try await harness.provider.forecast(at: oslo) }
            #expect(await harness.source.calls == calls, "asked before \(minutes) minutes")

            harness.clock.advance(by: 1)
            await #expect(throws: broken) { try await harness.provider.forecast(at: oslo) }
            calls += 1
            #expect(await harness.source.calls == calls, "not asked after \(minutes) minutes")
        }
    }

    @Test func successStartsThePausesOver() async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.fail(with: broken)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.prague()) }
        harness.clock.advance(by: 60)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.prague()) }
        harness.clock.advance(by: 120)
        await harness.source.fail(with: nil)
        _ = try await harness.provider.forecast(at: try Places.prague())

        await harness.source.fail(with: broken)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.oslo()) }
        harness.clock.advance(by: 60)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.oslo()) }

        #expect(await harness.source.calls == 5)
    }

    @Test(.timeLimit(.minutes(1)))
    func failuresSideBySideCountOnce() async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.fail(with: broken)
        await harness.source.hold()
        let places = [try Places.prague(), try Places.oslo(), try Places.sydney()]
        let tasks = places.map { place in Task { try await harness.provider.forecast(at: place) } }
        while await harness.source.calls < 3 {
            try Task.checkCancellation()
            await Task.yield()
        }
        await harness.source.release()
        for task in tasks {
            _ = await task.result
        }

        harness.clock.advance(by: 60)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.lima()) }
        #expect(await harness.source.calls == 4)
    }

    @Test func askingNowSkipsThePause() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.source.fail(with: broken)
        await #expect(throws: broken) { try await harness.provider.forecast(at: place) }
        await harness.source.fail(with: nil)

        _ = try await harness.provider.forecast(at: place, askingNow: true)
        #expect(await harness.source.calls == 2)
    }

    @Test(arguments: [ForecastError.offline, .cancelled])
    func noPauseAfter(error: ForecastError) async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.fail(with: error)
        await #expect(throws: error) { try await harness.provider.forecast(at: try Places.prague()) }
        await #expect(throws: error) { try await harness.provider.forecast(at: try Places.prague()) }
        #expect(await harness.source.calls == 2)
    }

    @Test func thePlaceIsNotAskedAgainForAMinute() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        // Every part but the first has a short life, so the store is soon incomplete.
        await harness.source.setLifetime(10)
        _ = try await harness.provider.forecast(at: place)

        harness.clock.advance(by: 59)
        await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }
        #expect(await harness.source.calls == 1)
        _ = try await harness.provider.forecast(at: try Places.oslo())
        #expect(await harness.source.calls == 2)

        harness.clock.advance(by: 1)
        _ = try await harness.provider.forecast(at: place)
        #expect(await harness.source.calls == 3)
    }

    @Test func anAnswerAlreadyExpiredIsAnErrorAndNotAskedForAgainAtOnce() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.source.setLifetime(0)
        let expired = ForecastError.unavailable(detail: "The forecast had already expired when it arrived")

        await #expect(throws: expired) { try await harness.provider.forecast(at: place) }
        await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }
        #expect(await harness.source.calls == 1)

        await #expect(throws: expired) { try await harness.provider.forecast(at: place, askingNow: true) }
        #expect(await harness.source.calls == 2)
    }

    @Test func anAnswerAlreadyExpiredLeavesTheLeftovers() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        await harness.store.save(forecast(at: place, date: harness.clock.now, current: 60), at: harness.clock.now)
        harness.clock.advance(by: 60)
        await harness.source.setLifetime(0)

        let first = try await harness.provider.forecast(at: place)
        #expect(first.current == nil && first.hours != nil)
        #expect(try await harness.provider.forecast(at: place) == first)
        #expect(await harness.source.calls == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func theCreditIsAskedForOnce() async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.hold()
        let tasks = (0..<3).map { _ in Task { try await harness.provider.credit() } }
        while await harness.provider.callersWaitingForCredit() < 3 {
            try Task.checkCancellation()
            await Task.yield()
        }
        await harness.source.release()

        for task in tasks {
            #expect(try await task.value == .example)
        }
        #expect(try await harness.provider.credit() == .example)
        #expect(await harness.source.creditCalls == 1)
    }

    @Test func aFailedCreditIsAskedForAgain() async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.fail(with: .offline)
        await #expect(throws: ForecastError.offline) { try await harness.provider.credit() }
        await harness.source.fail(with: nil)
        #expect(try await harness.provider.credit() == .example)
    }
}
