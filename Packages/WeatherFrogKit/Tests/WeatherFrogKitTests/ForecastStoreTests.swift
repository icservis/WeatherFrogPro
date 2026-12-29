import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct ForecastStoreTests {
    private let clock = TestClock()

    private func files(in directory: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []).sorted()
    }

    @Test func savesAcrossInstances() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let saved = forecast(at: try Places.prague(), date: clock.now)

        await ForecastStore(directory: directory).save(saved, at: clock.now)

        let store = ForecastStore(directory: directory)
        #expect(await store.forecast(for: saved.place, at: clock.now) == saved)
        #expect(await store.forecast(for: try Places.oslo(), at: clock.now) == nil)
    }

    @Test func placesSouthAndWestKeepTheirOwnFiles() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        for place in [try Places.sydney(), try Places.lima()] {
            await store.save(forecast(at: place, date: clock.now), at: clock.now)
        }

        #expect(files(in: directory) == ["-1205_-7704.forecast.json", "-3387_15121.forecast.json"])
        #expect(await store.forecast(for: try Places.lima(), at: clock.now)?.place == (try Places.lima()))
    }

    @Test func expiredPartsAreNotReturnedAndADeadFileIsDeleted() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now, current: 60), at: clock.now)

        let later = try #require(await store.forecast(for: place, at: clock.now.addingTimeInterval(60)))
        #expect(later.current == nil)
        #expect(later.hours != nil)
        // Wiped from the disk too, not only from the answer.
        let onDisk = try Data(contentsOf: directory.appending(path: try #require(files(in: directory).first)))
        #expect(try JSONDecoder().decode(Forecast.self, from: onDisk) == later)

        #expect(await store.forecast(for: place, at: clock.now.addingTimeInterval(3600)) == nil)
        #expect(files(in: directory).isEmpty)
    }

    @Test func savingWipesExpiredPartsOfOtherPlaces() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        await store.save(forecast(at: try Places.prague(), date: clock.now, current: 60), at: clock.now)

        clock.advance(by: 60)
        await store.save(forecast(at: try Places.oslo(), date: clock.now), at: clock.now)

        let prague = try Data(contentsOf: directory.appending(path: "5009_1442.forecast.json"))
        #expect(try JSONDecoder().decode(Forecast.self, from: prague).current == nil)
    }

    @Test func savingSweepsAwayDeadFilesAndLeavesStrangersAlone() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        await store.save(forecast(at: try Places.prague(), date: clock.now), at: clock.now)
        try Data("keep".utf8).write(to: directory.appending(path: "other.json"))

        clock.advance(by: 3600)
        await store.save(forecast(at: try Places.oslo(), date: clock.now), at: clock.now)

        #expect(files(in: directory) == ["5991_1075.forecast.json", "other.json"])
    }

    @Test(arguments: ["", "rubbish", "{}", nil] as [String?])
    func damagedFileIsAMiss(content: String?) async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        let saved = forecast(at: try Places.prague(), date: clock.now)
        await store.save(saved, at: clock.now)
        let file = directory.appending(path: try #require(files(in: directory).first))
        // `nil` truncates a good file.
        let damaged = try content.map { Data($0.utf8) } ?? Data(Data(contentsOf: file).dropLast(3))
        try damaged.write(to: file)

        #expect(await store.forecast(for: saved.place, at: clock.now) == nil)

        await store.save(saved, at: clock.now)
        #expect(await store.forecast(for: saved.place, at: clock.now) == saved)
    }

    /// Hours saved by a version before the dew point must be fetched again, never read as 0 degrees.
    @Test func aFileWithoutTheDewPointIsAMiss() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        let saved = Forecast.sample(at: try Places.prague(), date: clock.now)
        await store.save(saved, at: clock.now)
        let file = directory.appending(path: try #require(files(in: directory).first))
        let text = try String(contentsOf: file, encoding: .utf8)
        let older = text.replacing(/"dewPoint":-?[0-9.e-]+,?/, with: "").replacing(",}", with: "}")
        #expect(older != text)
        #expect((try? JSONSerialization.jsonObject(with: Data(older.utf8))) != nil)
        try Data(older.utf8).write(to: file)

        #expect(await store.forecast(for: saved.place, at: clock.now) == nil)
    }

    @Test func whatNobodyAskedForLongestGoesFirst() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory, maxEntries: 2)
        let open = try Places.prague(), left = try Places.oslo(), new = try Places.sydney()
        await store.save(forecast(at: open, date: clock.now), at: clock.now)
        clock.advance(by: 100)
        // Runs out in part, and wiping that is not asking for it.
        await store.save(forecast(at: left, date: clock.now, current: 150), at: clock.now)
        clock.advance(by: 100)
        // Another process, such as that of the widgets, looks into the same folder.
        #expect(await ForecastStore(directory: directory).forecast(for: open, at: clock.now) != nil)
        clock.advance(by: 100)
        await store.save(forecast(at: new, date: clock.now), at: clock.now)

        #expect(await store.forecast(for: open, at: clock.now) != nil)
        #expect(await store.forecast(for: left, at: clock.now) == nil)
        #expect(await store.forecast(for: new, at: clock.now) != nil)
    }

    @Test func unwritableDirectoryIsIgnored() async throws {
        let store = ForecastStore(directory: URL(filePath: "/dev/null/nowhere"))
        let saved = forecast(at: try Places.prague(), date: clock.now)
        await store.save(saved, at: clock.now)
        #expect(await store.forecast(for: saved.place, at: clock.now) == nil)
    }
}

/// A store for widgets, which keeps hours and days for longer than they are valid.
@Suite struct ForecastKeepTests {
    private static let hour: TimeInterval = 3600

    private let clock = TestClock()
    private let directory = temporaryDirectory()

    private func remove() { try? FileManager.default.removeItem(at: directory) }

    private func store() -> ForecastStore { ForecastStore(directory: directory, keep: 12 * Self.hour) }

    private func onDisk() throws -> Forecast? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        return try names.first.map {
            try JSONDecoder().decode(Forecast.self, from: Data(contentsOf: directory.appending(path: $0)))
        }
    }

    @Test func hoursAndDaysStayWithTheirOwnExpiry() async throws {
        defer { remove() }
        let store = store()
        let saved = forecast(at: try Places.prague(), date: clock.now, current: 300, warnings: 300)
        await store.save(saved, at: clock.now)
        clock.advance(by: 300)
        #expect(await store.forecast(for: saved.place, at: clock.now)?.hours == saved.hours)

        for _ in 1...11 {
            clock.advance(by: Self.hour)
            // Nobody but who asks for the last forecast is given any of it.
            #expect(await store.forecast(for: saved.place, at: clock.now) == nil)
            let last = try #require(await store.lastForecast(for: saved.place, at: clock.now))
            #expect(last.hours == saved.hours && last.days == saved.days && last.fetchedAt == saved.fetchedAt)
            #expect(last.current == nil && last.warnings == nil)
            #expect(try onDisk() == last)
        }
        clock.advance(by: Self.hour - 301)
        #expect(await store.lastForecast(for: saved.place, at: clock.now) != nil)
        clock.advance(by: 1)
        #expect(await store.lastForecast(for: saved.place, at: clock.now) == nil)
        #expect(try onDisk() == nil)
    }

    /// Also when another place is saved, which goes through all files.
    @Test func savingAnotherPlaceKeepsThemForTwelveHours() async throws {
        defer { remove() }
        let store = store()
        let prague = try Places.prague(), oslo = try Places.oslo()
        await store.save(forecast(at: prague, date: clock.now), at: clock.now)
        clock.advance(by: 11 * Self.hour)
        await store.save(forecast(at: oslo, date: clock.now), at: clock.now)
        #expect(await store.lastForecast(for: prague, at: clock.now)?.hours != nil)
        clock.advance(by: Self.hour)
        await store.save(forecast(at: oslo, date: clock.now), at: clock.now)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).count == 1)
    }

    @Test func aNewerForecastTakesItsPlace() async throws {
        defer { remove() }
        let store = store()
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now), at: clock.now)
        clock.advance(by: 5 * Self.hour)
        let newer = forecast(at: place, date: clock.now)
        await store.save(newer, at: clock.now)
        #expect(await store.lastForecast(for: place, at: clock.now) == newer)
        #expect(await store.forecast(for: place, at: clock.now) == newer)
    }

    /// Its warnings and days are valid, and the app would miss them.
    @Test func theNewestAnswerStandsThereAlsoWithoutHours() async throws {
        defer { remove() }
        let store = store()
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now), at: clock.now)
        clock.advance(by: 5 * Self.hour)
        let rest = forecast(at: place, date: clock.now, hours: 0)
        await store.save(rest, at: clock.now)
        #expect(await store.forecast(for: place, at: clock.now) == rest.unexpired(at: clock.now))
    }

    /// A road must not leave the time at which it passed a place.
    @Test func whoDoesNotWantToBeNotedIsNot() async throws {
        defer { remove() }
        let store = store()
        let saved = forecast(at: try Places.prague(), date: clock.now)
        await store.save(saved, at: clock.now)
        clock.advance(by: 60)
        #expect(await store.forecast(for: saved.place, at: clock.now, noting: false) == saved)
        let file = try #require(try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil).first)
        let asked = try #require(
            try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        #expect(abs(asked.timeIntervalSince(saved.fetchedAt)) < 1)
    }

    /// To look around for the current location is not to ask for the places there, which may go before the others.
    @Test func whoLooksAroundAsksForNone() async throws {
        defer { remove() }
        let store = store()
        let place = try Places.prague(), near = try #require(place.neighbours.first)
        let saved = clock.now
        await store.save(forecast(at: near, date: saved), at: saved)
        clock.advance(by: 60)
        #expect(await store.lastForecast(around: place, at: clock.now)?.place == near)
        let file = try #require(try FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil).first)
        let asked = try #require(
            try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        #expect(abs(asked.timeIntervalSince(saved)) < 1)
        // Fetched while the clock was ahead of time.
        #expect(await store.lastForecast(around: place, at: saved - 60) == nil)
    }

    /// The app's own folder has no widgets that need them.
    @Test func otherStoresAreStrict() async throws {
        defer { remove() }
        let store = ForecastStore(directory: directory)
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now), at: clock.now)
        clock.advance(by: Self.hour)
        #expect(await store.lastForecast(for: place, at: clock.now) == nil)
        #expect(try onDisk() == nil)
    }

    /// Only what is valid moves from there, and nothing else is kept there.
    @Test func theFormerFolderStaysStrict() async throws {
        defer { remove() }
        let former = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: former) }
        let old = forecast(at: try Places.prague(), date: clock.now)
        await ForecastStore(directory: former).save(old, at: clock.now)
        clock.advance(by: Self.hour)
        let store = ForecastStore(directory: directory, former: former, keep: 12 * Self.hour)
        #expect(await store.lastForecast(for: old.place, at: clock.now) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: former.path).isEmpty)
    }

    /// A kept forecast that has expired does not stand in the way of a valid one from the former folder.
    @Test func aValidOneFromTheFormerFolderReplacesAKeptOne() async throws {
        defer { remove() }
        let former = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: former) }
        let place = try Places.prague()
        await store().save(forecast(at: place, date: clock.now), at: clock.now)
        clock.advance(by: 3 * Self.hour)
        let newer = forecast(at: place, date: clock.now)
        await ForecastStore(directory: former).save(newer, at: clock.now)
        let store = ForecastStore(directory: directory, former: former, keep: 12 * Self.hour)
        #expect(await store.forecast(for: place, at: clock.now) == newer)
    }

    @Test func aDamagedFileIsAMissAndGoes() async throws {
        defer { remove() }
        let store = store()
        let place = try Places.prague()
        await store.save(forecast(at: place, date: clock.now), at: clock.now)
        clock.advance(by: 2 * Self.hour)
        let name = try #require(try FileManager.default.contentsOfDirectory(atPath: directory.path).first)
        try Data("rubbish".utf8).write(to: directory.appending(path: name))
        #expect(await store.lastForecast(for: place, at: clock.now) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    }

    /// With the clock set back it lives for as long as its own expiry says, as without keeping.
    @Test func aClockSetBackDoesNoHarm() async throws {
        defer { remove() }
        let store = store()
        let saved = forecast(at: try Places.prague(), date: clock.now)
        await store.save(saved, at: clock.now)
        clock.advance(by: -2 * Self.hour)
        #expect(await store.lastForecast(for: saved.place, at: clock.now) == saved)
        let later = clock.now.addingTimeInterval(2 * Self.hour)
        let odd = forecast(at: saved.place, date: later, hours: -7200, days: -7200)
        #expect(odd.kept(for: 12 * Self.hour, at: clock.now)?.hours == nil)
    }
}
