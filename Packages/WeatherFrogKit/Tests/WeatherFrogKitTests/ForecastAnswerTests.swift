import Foundation
import Testing
@testable import WeatherFrogKit

/// Why there is no newer weather, handed out beside what is left of the old.
@Suite struct ForecastAnswerTests {
    private let directory = temporaryDirectory()
    private let clock = TestClock()
    private let source: FakeSource
    private let store: ForecastStore
    private let provider: ForecastProvider
    private let broken = ForecastError.unavailable(detail: "Broken 1")

    init() {
        source = FakeSource(clock: clock)
        store = ForecastStore(directory: directory)
        provider = ForecastProvider(source: source, store: store, now: { [clock] in clock.now })
    }

    /// A stored forecast whose current weather has run out, so that there is a reason to ask.
    private func storeIncomplete(at place: Coordinate) async {
        await store.save(forecast(at: place, date: clock.now, current: 60), at: clock.now)
        clock.advance(by: 60)
    }

    private func remove() { try? FileManager.default.removeItem(at: directory) }

    @Test func aFreshForecastHasNoTrouble() async throws {
        defer { remove() }
        #expect(try await provider.answer(at: try Places.prague()).trouble == nil)
    }

    @Test func aFailedCallIsNamedBesideTheRest() async throws {
        defer { remove() }
        let place = try Places.prague()
        await storeIncomplete(at: place)
        await source.fail(with: .offline)

        let answer = try await provider.answer(at: place)
        #expect(answer.trouble == .offline)
        #expect(answer.forecast.current == nil && answer.forecast.hours != nil)
        // The widgets and alerts are told of it as before.
        #expect(try await provider.forecast(at: place) == answer.forecast)
    }

    @Test func aPostponedCallGivesTheReasonOfThePause() async throws {
        defer { remove() }
        let place = try Places.prague()
        await storeIncomplete(at: place)
        await source.fail(with: broken)
        await #expect(throws: broken) { try await provider.answer(at: try Places.oslo()) }

        let calls = await source.calls
        #expect(try await provider.answer(at: place).trouble == broken)
        #expect(await source.calls == calls)
    }

    @Test func aCompleteForecastHasNoTroubleDuringAPause() async throws {
        defer { remove() }
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now), at: clock.now)
        await source.fail(with: broken)
        await #expect(throws: broken) { try await provider.answer(at: try Places.oslo()) }

        #expect(try await provider.answer(at: place).trouble == nil)
    }

    @Test func aPlaceThatAnsweredAMomentAgoHasNoTrouble() async throws {
        defer { remove() }
        let place = try Places.prague()
        _ = try await provider.answer(at: place)
        // One part runs out at once.
        await store.save(forecast(at: place, date: clock.now, current: 10), at: clock.now)
        clock.advance(by: 20)

        #expect(try await provider.answer(at: place).trouble == nil)
        // Not even while another place keeps the service waiting.
        await source.fail(with: broken)
        await #expect(throws: broken) { try await provider.answer(at: try Places.oslo()) }
        #expect(try await provider.answer(at: place).trouble == nil)
        #expect(await source.calls == 2)
    }

    @Test func aFailureAfterTheLastAnswerIsNotForgottenWithinTheMinute() async throws {
        defer { remove() }
        let place = try Places.prague()
        _ = try await provider.answer(at: place)
        await store.save(forecast(at: place, date: clock.now, current: 10), at: clock.now)
        clock.advance(by: 20)
        await source.fail(with: .offline)

        #expect(try await provider.answer(at: place, askingNow: true).trouble == .offline)
        #expect(try await provider.answer(at: place).trouble == .offline)
    }

    @Test func aCancelledCallIsNoTrouble() async throws {
        defer { remove() }
        let place = try Places.prague()
        await storeIncomplete(at: place)
        await source.fail(with: .cancelled)

        #expect(try await provider.answer(at: place).trouble == nil)
    }

    @Test func theNextSuccessEndsTheTrouble() async throws {
        defer { remove() }
        let place = try Places.prague()
        await storeIncomplete(at: place)
        await source.fail(with: .offline, once: true)

        #expect(try await provider.answer(at: place).trouble == .offline)
        let answer = try await provider.answer(at: place)
        #expect(answer.trouble == nil && answer.forecast.current != nil)
    }
}
