import Foundation
import Testing
@testable import WeatherFrogKit

/// The move from the app's own folder to the shared one, with real files.
@Suite struct SharedFolderTests {
    private let files = FileManager.default
    private let root = temporaryDirectory()
    private let clock = TestClock()

    private var own: URL { root.appending(path: "own/Places.json") }
    private var shared: SharedFolder { SharedFolder(root.appending(path: "group")) }

    private func remove() { try? files.removeItem(at: root) }

    private func book(_ ids: Int...) throws -> PlaceBook {
        var book = PlaceBook()
        for id in ids {
            book.pin(try #require(Place(town: Town(
                id: id, name: "\(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
                longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1))))
        }
        return book
    }

    private func names(in folder: URL) throws -> [String] {
        try files.contentsOfDirectory(atPath: folder.path).sorted()
    }

    @Test func theBookIsCopiedOnceAndTheOwnOneStays() async throws {
        defer { remove() }
        try await PlaceStore(file: own).save(try book(1, 2))
        let before = try Data(contentsOf: own)

        let file = shared.takeOver(own)
        #expect(file == shared.file("Places.json"))
        #expect(PlaceStore.peek(at: file) == (try book(1, 2)))
        #expect(try names(in: file.deletingLastPathComponent()) == ["Places.json"])

        // What is changed since then is newer than the own one.
        try await PlaceStore(file: file).save(try book(3))
        #expect(shared.takeOver(own) == file)
        #expect(PlaceStore.peek(at: file) == (try book(3)))
        // An app without the group finds what it had.
        #expect(try Data(contentsOf: own) == before)
    }

    /// The places from the day of the move would otherwise come back one launch after the damage.
    @Test func aDamagedSharedBookDoesNotBringTheOwnOneBack() async throws {
        defer { remove() }
        try await PlaceStore(file: own).save(try book(1, 2))
        let file = shared.takeOver(own)
        try await PlaceStore(file: file).save(try book(3))
        try Data("{".utf8).write(to: file)

        for _ in 1...2 {
            #expect(shared.takeOver(own) == file)
            #expect(await PlaceStore(file: file).load() == PlaceBook())
        }
        #expect(try names(in: file.deletingLastPathComponent()) == ["Places.json.damaged"])
        #expect(PlaceStore.peek(at: own) == (try book(1, 2)))
    }

    @Test func withoutAnOwnBookTheSharedOneIsUsed() {
        defer { remove() }
        #expect(shared.takeOver(own) == shared.file("Places.json"))
        #expect(!files.fileExists(atPath: root.path))
    }

    /// The remains of a copy that broke off are no book, and the next launch makes a whole one.
    @Test func aCopyThatBrokeOffDoesNoHarm() async throws {
        defer { remove() }
        try await PlaceStore(file: own).save(try book(1))
        let part = shared.file("Places.json.part")
        try files.createDirectory(at: part.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"version":1,"bo"#.utf8).write(to: part)
        #expect(PlaceStore.peek(at: shared.file("Places.json")) == PlaceBook())

        #expect(PlaceStore.peek(at: shared.takeOver(own)) == (try book(1)))
        #expect(try names(in: part.deletingLastPathComponent()) == ["Places.json"])
    }

    /// A folder in the file's place stands for a file that cannot be opened, as on a locked device.
    @Test func aBookThatCannotBeReadIsNotReplacedByAnEmptyOne() async throws {
        defer { remove() }
        try files.createDirectory(at: own, withIntermediateDirectories: true)
        #expect(shared.takeOver(own) == own)
        #expect(!files.fileExists(atPath: shared.file("Places.json").path))

        try files.removeItem(at: own)
        try await PlaceStore(file: own).save(try book(1))
        #expect(PlaceStore.peek(at: shared.takeOver(own)) == (try book(1)))
    }

    @Test func aSharedFolderThatCannotBeWrittenLeavesTheOwnBookInUse() async throws {
        defer { remove() }
        try await PlaceStore(file: own).save(try book(1))
        #expect(SharedFolder(URL(filePath: "/dev/null/nowhere")).takeOver(own) == own)
    }

    @Test func forecastsAreSharedOnlyWithTheSwitchOn() {
        #expect(shared.forecasts("Forecasts", areShared: true) != nil)
        #expect(shared.forecasts("Forecasts", areShared: false) == nil)
    }

    @Test func onlyValidAndNewerForecastsMove() async throws {
        defer { remove() }
        let old = root.appending(path: "own/Forecasts")
        let folder = try #require(shared.forecasts("Forecasts", areShared: true))
        let prague = forecast(at: try Places.prague(), date: clock.now)
        let oslo = forecast(at: try Places.oslo(), date: clock.now)
        let lima = forecast(at: try Places.lima(), date: clock.now, current: 60, hours: 60, days: 60, warnings: 60)
        for one in [prague, oslo, lima] { await ForecastStore(directory: old).save(one, at: clock.now) }
        clock.advance(by: 120)
        let newer = forecast(at: oslo.place, date: clock.now)
        await ForecastStore(directory: folder).save(newer, at: clock.now)

        let store = ForecastStore(directory: folder, former: old)
        #expect(await store.forecast(for: prague.place, at: clock.now) == prague)
        #expect(await store.forecast(for: oslo.place, at: clock.now) == newer)
        #expect(await store.forecast(for: lima.place, at: clock.now) == nil)
        // The own ones that are valid stay, and no expired one is kept anywhere.
        #expect(try names(in: old).count == 2)
        #expect(try names(in: folder).count == 2)
    }

    /// Two stores stand for app and widget.
    @Test func bothMayWriteForecastsAtOnce() async throws {
        defer { remove() }
        let folder = try #require(shared.forecasts("Forecasts", areShared: true))
        let place = try Places.prague()
        let now = clock.now
        let all = (0..<40).map { forecast(at: place, date: now.addingTimeInterval(Double($0))) }
        await ForecastStore(directory: folder).save(all[0], at: now)
        await withTaskGroup(of: Void.self) { group in
            for half in 0..<2 {
                group.addTask {
                    let store = ForecastStore(directory: folder)
                    for index in stride(from: half, to: all.count, by: 2) { await store.save(all[index], at: now) }
                }
            }
            group.addTask {
                let reader = ForecastStore(directory: folder)
                for _ in 0..<100 {
                    let found = await reader.forecast(for: place, at: now)
                    #expect(found.map(all.contains) == true)
                }
            }
        }
        #expect(try names(in: folder).count == 1)
    }

    @Test func aWidgetReadsAWholeBookWhileTheAppWrites() async throws {
        defer { remove() }
        let file = shared.file("Places.json")
        let books = [try book(1), try book(1, 2, 3)]
        try await PlaceStore(file: file).save(books[0])
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                let store = PlaceStore(file: file)
                for index in 0..<100 { try? await store.save(books[index % 2]) }
            }
            group.addTask {
                for _ in 0..<200 { #expect(PlaceStore.peek(at: file).map(books.contains) == true) }
            }
        }
    }

    /// The widget's provider finds the app's forecast and asks nobody. The app's own is told of what is new only.
    @Test func theWidgetUsesTheForecastOfTheApp() async throws {
        defer { remove() }
        let folder = try #require(shared.forecasts("Forecasts", areShared: true))
        let place = try Places.prague()
        let source = FakeSource(clock: clock)
        let (news, teller) = AsyncStream.makeStream(of: Coordinate.self)
        let app = ForecastProvider(
            source: source, store: ForecastStore(directory: folder), now: { [clock] in clock.now },
            onNew: { teller.yield($0) })
        let widget = ForecastProvider(
            source: source, store: ForecastStore(directory: folder), now: { [clock] in clock.now })

        let fresh = try await app.forecast(at: place)
        #expect(try await widget.forecast(at: place, needing: WidgetTimeline.need(at: clock.now)) == fresh)
        #expect(await source.calls == 1)

        // The other way round the widget has it already.
        clock.advance(by: 55 * 60)
        let next = try await widget.forecast(at: place, needing: WidgetTimeline.need(at: clock.now))
        #expect(try await app.forecast(at: place) == next)
        #expect(await source.calls == 2)
        teller.finish()
        #expect(await news.reduce(into: []) { $0.append($1) } == [place])
    }
}
