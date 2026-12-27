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
