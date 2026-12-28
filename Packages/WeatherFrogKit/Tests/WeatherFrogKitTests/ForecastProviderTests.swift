import Foundation
import OSLog
import Testing
@testable import WeatherFrogKit

/// A provider wired to a fake source, a test clock and a fresh temporary store.
private struct Harness {
    let directory = temporaryDirectory()
    let clock = TestClock()
    let source: FakeSource
    let store: ForecastStore
    let provider: ForecastProvider

    /// - Parameter store: in place of the one an app has.
    init(store: ForecastStore? = nil) {
        source = FakeSource(clock: clock)
        self.store = store ?? ForecastStore(directory: directory)
        provider = ForecastProvider(source: source, store: self.store, now: { [clock] in clock.now })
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

    /// A widget is given what has expired only when there is nothing else, and nobody else is given it at all.
    @Test func theLastForecastIsForWhoAsksForIt() async throws {
        let directory = temporaryDirectory()
        let harness = Harness(store: ForecastStore(directory: directory, keep: 12 * 3600))
        defer { try? FileManager.default.removeItem(at: directory) }
        let place = try Places.prague(), here = Place(kind: .here(near: nil), coordinate: place)
        #expect(await harness.provider.lastForecast(at: here) == nil)
        let saved = forecast(at: place, date: harness.clock.now, current: 300, warnings: 300)
        await harness.store.save(saved, at: harness.clock.now)
        #expect(await harness.provider.lastForecast(at: here) == saved)

        await harness.source.fail(with: broken)
        harness.clock.advance(by: 8 * 3600)
        await #expect(throws: broken) { try await harness.provider.forecast(at: place, needing: .hours) }
        #expect(await harness.provider.storedForecast(at: place) == nil)
        let last = try #require(await harness.provider.lastForecast(at: here))
        #expect(last.hours == saved.hours && last.days == saved.days)
        #expect(last.current == nil && last.warnings == nil)
        #expect(await harness.source.calls == 1)

        await harness.source.fail(with: nil)
        let fresh = try await harness.provider.forecast(at: place, askingNow: true)
        #expect(await harness.provider.lastForecast(at: here) == fresh)
        harness.clock.advance(by: 12 * 3600)
        #expect(await harness.provider.lastForecast(at: here) == nil)
    }

    /// The days expired and the hours did not. A widget is given the days as well, each part with its own expiry.
    @Test func theLastForecastKeepsItsDaysWhileTheHoursAreValid() async throws {
        let directory = temporaryDirectory()
        let harness = Harness(store: ForecastStore(directory: directory, keep: 12 * 3600))
        defer { try? FileManager.default.removeItem(at: directory) }
        let place = Place(kind: .here(near: nil), coordinate: try Places.prague())
        let saved = forecast(at: place.coordinate, date: harness.clock.now, hours: 3600, days: 1800)
        await harness.store.save(saved, at: harness.clock.now)
        await harness.source.fail(with: broken)
        harness.clock.advance(by: 2400)

        let answer = try await harness.provider.forecast(at: place.coordinate)
        #expect(answer.hours != nil && answer.days == nil)
        let last = try #require(await harness.provider.lastForecast(at: place, after: answer))
        #expect(last.hours == saved.hours && last.days == saved.days)
    }

    /// What the disk has refused is still known from the answer, for a moment or for as long as its caller has it.
    @Test func theLastForecastIsTheNewestOne() async throws {
        let directory = temporaryDirectory()
        let harness = Harness(store: ForecastStore(directory: directory, keep: 12 * 3600))
        defer { try? FileManager.default.removeItem(at: directory) }
        let place = Place(kind: .here(near: nil), coordinate: try Places.prague())
        let old = forecast(at: place.coordinate, date: harness.clock.now)
        await harness.store.save(old, at: harness.clock.now)
        harness.clock.advance(by: 3 * 3600)
        let answer = try await harness.provider.forecast(at: place.coordinate)
        // As if that had never been written.
        let file = try #require(try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil).first)
        try JSONEncoder().encode(old).write(to: file)

        #expect(await harness.provider.lastForecast(at: place) == answer)
        harness.clock.advance(by: 120)
        #expect(await harness.provider.lastForecast(at: place)?.fetchedAt == old.fetchedAt)
        #expect(await harness.provider.lastForecast(at: place, after: answer) == answer)
    }

    /// A few metres may lead over the edge of a cell. No town and no pin moves, so there it would be another place.
    @Test func onlyTheCurrentLocationLooksAround() async throws {
        let directory = temporaryDirectory()
        let harness = Harness(store: ForecastStore(directory: directory, keep: 12 * 3600))
        defer { try? FileManager.default.removeItem(at: directory) }
        func save(_ latitude: Double, _ longitude: Double) async throws -> Forecast {
            let place = try #require(Coordinate(latitude: latitude, longitude: longitude))
            let saved = forecast(at: place, date: harness.clock.now)
            await harness.store.save(saved, at: harness.clock.now)
            harness.clock.advance(by: 60)
            return saved
        }
        func last(_ kind: Place.Kind) async throws -> Forecast? {
            await harness.provider.lastForecast(at: Place(kind: kind, coordinate: try Places.prague()))
        }
        _ = try await save(50.1, 14.41)
        let newest = try await save(50.08, 14.43)
        // Two cells away.
        _ = try await save(50.11, 14.42)
        harness.clock.advance(by: 5 * 3600)

        #expect(try await last(.here(near: nil))?.place == newest.place)
        #expect(try await last(.here(near: nil))?.hours == newest.hours)
        #expect(try await last(.pin(id: UUID(), name: nil, near: nil)) == nil)
        let town = try #require(Place(town: Town(
            id: 1, name: "Town", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50.09,
            longitude: 14.42, timeZoneIdentifier: "Europe/Prague", population: 1)))
        #expect(await harness.provider.lastForecast(at: town) == nil)
        // The app and all who ask the usual way are never given it.
        #expect(await harness.provider.storedForecast(at: try Places.prague()) == nil)
        #expect(await harness.source.calls == 0)

        // Its own cell counts no more than these: the newest is shown.
        for (age, place) in [(-3600.0, newest.place), (3600, try Places.prague())] {
            let own = forecast(at: try Places.prague(), date: newest.fetchedAt + age)
            await harness.store.save(own, at: own.fetchedAt)
            #expect(try await last(.here(near: nil))?.place == place)
        }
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

    /// A page is open, and the list beside it asks for everything it holds.
    @Test func aLongListLeavesTheOpenPlaceItsWeather() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let open = try Places.prague()
        let shown = try await harness.provider.forecast(at: open)
        // With the open one these are as many as the store keeps.
        for index in 0..<63 {
            harness.clock.advance(by: 0.5)
            let listed = try #require(Coordinate(latitude: Double(index), longitude: 20))
            _ = try await harness.provider.forecast(at: listed, needing: .hours)
        }

        #expect(try await harness.provider.answer(at: open) == ForecastAnswer(forecast: shown))
        harness.clock.advance(by: 60)
        #expect(try await harness.provider.answer(at: open) == ForecastAnswer(forecast: shown))
        #expect(await harness.source.calls == 64)
    }

    /// Whatever became of the file, as on a full disk.
    @Test func anAnswerThatCouldNotBeStoredHoldsForAMinute() async throws {
        let harness = Harness(store: ForecastStore(directory: URL(filePath: "/dev/null/nowhere")))
        let place = try Places.prague()
        let first = try await harness.provider.forecast(at: place)

        harness.clock.advance(by: 59)
        #expect(try await harness.provider.answer(at: place) == ForecastAnswer(forecast: first))
        #expect(await harness.provider.storedForecast(at: place) == first)
        #expect(try await harness.provider.forecast(at: place, askingNow: true) == first)
        #expect(await harness.source.calls == 1)

        harness.clock.advance(by: 1)
        #expect(await harness.provider.storedForecast(at: place) == nil)
        #expect(try await harness.provider.forecast(at: place) != first)
        #expect(await harness.source.calls == 2)
    }

    @Test func anOldFileDoesNotStandInForAnAnswerThatCouldNotBeStored() async throws {
        let harness = Harness()
        let files = FileManager.default
        defer {
            try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: harness.directory.path)
            harness.remove()
        }
        let place = try Places.prague()
        let old = forecast(at: place, date: harness.clock.now, current: 60, hours: 60)
        await harness.store.save(old, at: harness.clock.now)
        harness.clock.advance(by: 60)
        try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: harness.directory.path)
        let first = try await harness.provider.forecast(at: place)

        harness.clock.advance(by: 1)
        #expect(await harness.store.forecast(for: place, at: harness.clock.now)?.fetchedAt == old.fetchedAt)
        #expect(await harness.provider.storedForecast(at: place) == first)
        #expect(try await harness.provider.answer(at: place) == ForecastAnswer(forecast: first))
        #expect(try await harness.provider.forecast(at: place, needing: .hours) == first)
        #expect(await harness.source.calls == 1)
    }

    @Test func aClockSetBackDoesNotStretchTheMinute() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        // Expired by the new time too.
        await harness.source.setLifetime(-48 * 3600)
        await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }

        harness.clock.advance(by: -24 * 3600)
        await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }
        #expect(await harness.source.calls == 2)
        // The minute holds by the new time too.
        await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }
        #expect(await harness.source.calls == 2)
    }

    @Test func aClockSetBackDoesNotStretchThePause() async throws {
        let harness = Harness()
        defer { harness.remove() }
        await harness.source.fail(with: broken)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.prague()) }

        harness.clock.advance(by: -24 * 3600)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.oslo()) }
        #expect(await harness.source.calls == 2)
        await #expect(throws: broken) { try await harness.provider.forecast(at: try Places.oslo()) }
        #expect(await harness.source.calls == 2)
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

    /// The page only says that there is none. Why stands in the log, without the place.
    @Test func whyThereIsNoWeatherIsLogged() async throws {
        let harness = Harness()
        defer { harness.remove() }
        let place = try Places.prague()
        let mark = "Broken \(UUID())"
        await harness.source.fail(with: .unavailable(detail: mark))
        // The second one is not asked for, because of the pause.
        for _ in 1...2 {
            await #expect(throws: ForecastError.self) { try await harness.provider.forecast(at: place) }
        }
        #expect(await harness.source.calls == 1)

        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let lines = try store.getEntries(matching: NSPredicate(format: "category == 'weather'")).map(\.composedMessage)
        #expect(lines.count { $0 == "No new weather: unavailable, \(mark)" } == 2)
        // Those of all other tests as well.
        for number in [place.latitude, place.longitude] { #expect(!lines.contains { $0.contains("\(number)") }) }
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
