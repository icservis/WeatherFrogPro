import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct ForecastStoreTests {
    private let clock = TestClock()

    private func entry(_ text: String, age: TimeInterval = 0) -> StoredResponse {
        StoredResponse(
            body: Data(text.utf8), savedAt: clock.now.addingTimeInterval(-age),
            expires: clock.now, lastModified: "yesterday", isStale: true)
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "wfk-store-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    @Test func savesAcrossInstancesAndKeepsTheBodyVerbatim() async {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let saved = entry("{\n  \"a\": 1\n}\n")

        await ForecastStore(directory: directory).save(saved, for: "key")

        #expect(await ForecastStore(directory: directory).response(for: "key") == saved)
        #expect(await ForecastStore(directory: directory).response(for: "other") == nil)
    }

    @Test(arguments: ["", "rubbish", "rubbish\nmore", "{}\nbody", nil] as [String?])
    func damagedFileIsAMiss(content: String?) async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory)
        await store.save(entry("body body"), for: "key")
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let file = try #require(files.first)
        // `nil` truncates a good file.
        let damaged = try content.map { Data($0.utf8) } ?? Data(Data(contentsOf: file).dropLast(3))
        try damaged.write(to: file)

        #expect(await store.response(for: "key") == nil)

        await store.save(entry("new"), for: "key")
        #expect(await store.response(for: "key")?.body == Data("new".utf8))
    }

    @Test func dropsTheOldestAndLeavesOtherFilesAlone() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ForecastStore(directory: directory, maxEntries: 2)
        await store.save(entry("b", age: 100), for: "b")
        let foreign = directory.appending(path: "other.txt")
        try Data("keep".utf8).write(to: foreign)
        await store.save(entry("a", age: 200), for: "a")

        await store.save(entry("c"), for: "c")

        #expect(await store.response(for: "a") == nil)
        #expect(await store.response(for: "b") != nil)
        #expect(await store.response(for: "c") != nil)
        #expect(FileManager.default.fileExists(atPath: foreign.path))
    }

    @Test func unwritableDirectoryIsIgnored() async {
        let store = ForecastStore(directory: URL(filePath: "/dev/null/nowhere"))
        await store.save(entry("x"), for: "key")
        #expect(await store.response(for: "key") == nil)
    }
}
