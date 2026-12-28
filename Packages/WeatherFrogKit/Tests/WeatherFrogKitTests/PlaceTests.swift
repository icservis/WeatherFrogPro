import Foundation
import Testing
@testable import WeatherFrogKit

private func town(_ id: Int, zone: String, longitude: Double = 14.42) -> Town {
    Town(
        id: id, name: "Town \(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
        latitude: 50.09, longitude: longitude, timeZoneIdentifier: zone, population: 1000)
}

private func coordinate(longitude: Double = 14.42) throws -> Coordinate {
    try #require(Coordinate(latitude: 50.09, longitude: longitude))
}

private func pin(_ number: Int = 1, name: String? = nil, near: Town? = nil, longitude: Double = 14.42) throws -> Place {
    let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-00000000000\(number)"))
    return Place(kind: .pin(id: id, name: name, near: near), coordinate: try coordinate(longitude: longitude))
}

private func place(_ id: Int) throws -> Place {
    try #require(Place(town: town(id, zone: "Europe/Prague")))
}

private func instant(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
}

struct NeighbourTests {
    private func neighbours(_ latitude: Double, _ longitude: Double) throws -> [String] {
        let place = try #require(Coordinate(latitude: latitude, longitude: longitude))
        #expect(!place.neighbours.contains(place))
        return place.neighbours.map { "\($0.latitude) \($0.longitude)" }
    }

    @Test func eightCellsAround() throws {
        #expect(try neighbours(50.094, 14.416) == [
            "50.08 14.41", "50.08 14.42", "50.08 14.43", "50.09 14.41", "50.09 14.43", "50.1 14.41", "50.1 14.42",
            "50.1 14.43",
        ])
        #expect(try neighbours(0, 0) == [
            "-0.01 -0.01", "-0.01 0.0", "-0.01 0.01", "0.0 -0.01", "0.0 0.01", "0.01 -0.01", "0.01 0.0", "0.01 0.01",
        ])
    }

    @Test(arguments: [(90.0, "89.99"), (-90, "-89.99")])
    func noneBeyondThePole(latitude: Double, next: String) throws {
        let pole = "\(latitude)"
        #expect(Set(try neighbours(latitude, 10)) == [
            "\(pole) 9.99", "\(pole) 10.01", "\(next) 9.99", "\(next) 10.0", "\(next) 10.01",
        ])
    }

    /// The meridian itself is one place under two names.
    @Test func acrossTheDateLine() throws {
        func row(_ longitude: Double) throws -> [String] {
            try neighbours(-17, longitude).filter { $0.hasPrefix("-17.0 ") }.map { String($0.dropFirst(6)) }
        }
        #expect(try row(179.99) == ["179.98", "-180.0", "180.0"])
        #expect(try row(180) == ["179.99", "-180.0", "-179.99"])
        #expect(try row(-180) == ["179.99", "180.0", "-179.99"])
        #expect(try row(-179.99) == ["-180.0", "180.0", "-179.98"])
    }
}

struct PlaceTests {
    @Test func idsAreStable() throws {
        #expect(try place(3_067_696).id == "town-3067696")
        #expect(try pin().id == "pin-00000000-0000-0000-0000-000000000001")
        #expect(Place(kind: .here(near: nil), coordinate: try coordinate()).id == "here")
    }

    @Test(arguments: [(14.42, 1), (-0.1, 0), (-74.0, -5), (151.2, 10), (179.9, 12), (-179.9, -12)])
    func withoutATownTheZoneComesFromTheLongitude(longitude: Double, hours: Int) throws {
        #expect(try pin(longitude: longitude).timeZone.secondsFromGMT() == hours * 3600)
    }

    @Test func theTownGivesTheZoneBeforeAForecast() throws {
        #expect(try pin(near: town(1, zone: "Asia/Kolkata")).timeZone.identifier == "Asia/Kolkata")
        #expect(try place(1).timeZone(startOfDay: nil).identifier == "Europe/Prague")
    }

    @Test func anUnknownZoneFallsBackToTheLongitude() throws {
        #expect(try pin(near: town(1, zone: "Nowhere/Nothing")).timeZone.secondsFromGMT() == 3600)
    }

    @Test func aTownKeepsItsZoneWhateverTheDayStart() throws {
        let start = try instant("2026-06-10T03:00:00Z")
        #expect(try place(1).timeZone(startOfDay: start).identifier == "Europe/Prague")
    }

    /// Ordinary days, both nights on which the clocks change, and a night that has no midnight.
    @Test(arguments: [
        ("Europe/Prague", "2026-06-09T22:00:00Z"),
        ("Europe/Prague", "2026-03-28T23:00:00Z"),
        ("Europe/Prague", "2026-03-29T22:00:00Z"),
        ("Europe/Prague", "2026-10-24T22:00:00Z"),
        ("Europe/Prague", "2026-10-25T23:00:00Z"),
        ("America/Santiago", "2026-09-06T04:00:00Z"),
        ("Asia/Kathmandu", "2026-06-09T18:15:00Z"),
    ])
    func aMidnightInTheTownKeepsItsZone(zone: String, start: String) throws {
        let near = town(1, zone: zone)
        for spot in [try pin(near: near), Place(kind: .here(near: near), coordinate: try coordinate())] {
            #expect(spot.timeZone(startOfDay: try instant(start)).identifier == zone)
        }
    }

    /// The nearest town can be across a border: then the day start decides.
    @Test(arguments: [
        // Spain, next to a Portuguese town.
        ("Europe/Lisbon", -7.0, "2026-06-09T22:00:00Z", 2.0),
        // India, next to a town in Pakistan.
        ("Asia/Karachi", 74.6, "2026-06-09T18:30:00Z", 5.5),
        // Nepal, next to an Indian town.
        ("Asia/Kolkata", 85.0, "2026-06-09T18:15:00Z", 5.75),
        // China, next to a town in Nepal.
        ("Asia/Kathmandu", 85.4, "2026-06-09T16:00:00Z", 8.0),
    ])
    func anotherMidnightGivesAFixedOffset(zone: String, longitude: Double, start: String, hours: Double) throws {
        let spot = try pin(near: town(1, zone: zone), longitude: longitude)
        #expect(spot.timeZone(startOfDay: try instant(start)).secondsFromGMT() == Int(hours * 3600))
    }

    /// One instant is midnight both at +14 and at -10: the longitude, or the town, tells which.
    @Test(arguments: [
        // The town's offset says +13, so +14 is closer to it than -10.
        ("Pacific/Apia", -157.4, "2026-06-09T10:00:00Z", 14),
        // Without a town the longitude decides.
        (nil, -155.0, "2026-06-09T10:00:00Z", -10),
        (nil, 179.0, "2026-06-09T11:00:00Z", 13),
        (nil, -170.0, "2026-06-09T11:00:00Z", -11),
        (nil, -176.0, "2026-06-09T12:00:00Z", -12),
    ] as [(String?, Double, String, Int)])
    func theOffsetClosestToTheExpectedOneWins(zone: String?, longitude: Double, start: String, hours: Int) throws {
        let spot = try pin(near: zone.map { town(1, zone: $0, longitude: longitude) }, longitude: longitude)
        #expect(spot.timeZone(startOfDay: try instant(start)).secondsFromGMT() == hours * 3600)
    }
}

struct PlaceBookTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func usedPlacesAreNewestFirstAndMoveUp() throws {
        var book = PlaceBook()
        book.use(try place(1), at: start)
        book.use(try place(2), at: start + 1)
        #expect(book.recent.map(\.place.id) == ["town-2", "town-1"])
        book.use(try place(1), at: start + 2)
        #expect(book.recent.map(\.place.id) == ["town-1", "town-2"])
        #expect(book.recent.map(\.lastUsed) == [start + 2, start + 1])
    }

    @Test func aPinnedPlaceDoesNotBecomeRecent() throws {
        var book = PlaceBook()
        book.use(try place(1), at: start)
        book.pin(try place(1))
        book.pin(try place(1))
        #expect(book.pinned.map(\.id) == ["town-1"])
        #expect(book.recent.isEmpty)
        book.use(try place(1), at: start + 1)
        #expect(book.recent.isEmpty)
    }

    @Test func unpinningMakesItRecent() throws {
        var book = PlaceBook()
        book.pin(try pin(name: "Cottage"))
        // The pinned entry, with its name, not the one passed in.
        book.unpin(try pin(), at: start)
        #expect(book.pinned.isEmpty)
        #expect(book.recent == [.init(place: try pin(name: "Cottage"), lastUsed: start)])
        book.unpin(try pin(), at: start + 5)
        #expect(book.recent.map(\.lastUsed) == [start])
    }

    @Test func removingTakesItFromBothLists() throws {
        var book = PlaceBook()
        book.pin(try place(1))
        book.use(try place(2), at: start)
        book.remove(try place(1))
        book.remove(try place(2))
        #expect(book == PlaceBook())
    }

    @Test func theCurrentLocationIsNeverKept() throws {
        var book = PlaceBook()
        let here = Place(kind: .here(near: nil), coordinate: try coordinate())
        book.pin(here)
        book.use(here, at: start)
        #expect(book == PlaceBook())
        #expect(book.place(withID: "here") == nil)
    }

    @Test func addingAnotherBookKeepsBoth() throws {
        let earlier = try instant("2026-12-01T10:00:00Z"), later = try instant("2026-12-01T11:00:00Z")
        var saved = PlaceBook()
        saved.pin(try place(1))
        saved.use(try place(2), at: earlier)
        var changed = PlaceBook()
        changed.pin(try place(2))
        changed.use(try place(3), at: later)

        saved.add(changed)

        #expect(saved.pinned == [try place(1), try place(2)])
        #expect(saved.recent.map(\.place) == [try place(3)])
    }

    @Test func placesAreFoundByID() throws {
        var book = PlaceBook()
        book.pin(try place(1))
        book.use(try place(2), at: start)
        #expect(book.place(withID: "town-1") == (try place(1)))
        #expect(book.place(withID: "town-2") == (try place(2)))
        #expect(book.place(withID: "town-3") == nil)
    }

    @Test(arguments: [
        ([0], 3, [2, 3, 1, 4]),
        ([3], 0, [4, 1, 2, 3]),
        ([0, 2], 4, [2, 4, 1, 3]),
        ([1, 3], 1, [1, 2, 4, 3]),
        ([1], 1, [1, 2, 3, 4]),
        ([1], 2, [1, 2, 3, 4]),
        ([9], 0, [1, 2, 3, 4]),
        ([0], 99, [2, 3, 4, 1]),
        ([3], -1, [4, 1, 2, 3]),
    ])
    func movesPinnedPlaces(from: [Int], to: Int, order: [Int]) throws {
        var book = PlaceBook()
        for id in 1...4 { book.pin(try place(id)) }
        book.movePinned(fromOffsets: IndexSet(from), toOffset: to)
        #expect(book.pinned.map(\.id) == order.map { "town-\($0)" })
    }

    @Test(arguments: [
        ("Cottage", "Cottage"),
        ("  Cottage \n", "Cottage"),
        ("", nil),
        ("   ", nil),
        (String(repeating: "a", count: 70), String(repeating: "a", count: 60)),
        (String(repeating: "a", count: 59) + " bcd", String(repeating: "a", count: 59)),
    ] as [(String, String?)])
    func renamesAPin(typed: String, kept: String?) throws {
        let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        var book = PlaceBook()
        book.pin(try pin(name: "Old"))
        book.use(try pin(2, name: "Other"), at: start)
        book.rename(pin: id, to: typed)
        #expect(book.pinned == [try pin(name: kept)])
        #expect(book.recent.map(\.place) == [try pin(2, name: "Other")])
    }

    @Test(arguments: [(172_799, true), (172_800, false), (172_801, false), (-3600, true)] as [(TimeInterval, Bool)])
    func forgetsPlacesUnusedForTwoDays(age: TimeInterval, kept: Bool) throws {
        var book = PlaceBook()
        book.pin(try place(1))
        book.use(try place(2), at: start - age)
        book.forgetOld(at: start)
        #expect(book.recent.count == (kept ? 1 : 0))
        #expect(book.pinned.count == 1)
    }

    @Test func aDateInTheFutureCountsAsNow() throws {
        var book = PlaceBook()
        book.use(try place(1), at: start + 1_000_000)
        book.forgetOld(at: start)
        #expect(book.recent.map(\.lastUsed) == [start])
        book.forgetOld(at: start + 48 * 3600)
        #expect(book.recent.isEmpty)
    }
}

struct PlaceStoreTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func book() throws -> PlaceBook {
        var book = PlaceBook()
        book.pin(try pin(name: "Cottage", near: town(1, zone: "Europe/Prague")))
        book.pin(try place(2))
        book.use(try place(3), at: start)
        book.use(try place(4), at: start + 1)
        return book
    }

    @Test func savesAndLoadsInAFolderItMakes() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "deeper/places.json")
        #expect(await PlaceStore(file: file).load() == PlaceBook())
        try await PlaceStore(file: file).save(try book())
        #expect(await PlaceStore(file: file).load() == (try book()))
        #expect(try String(contentsOf: file, encoding: .utf8).contains("\"version\":1"))
    }

    static let unreadable = [
        "", "rubbish", "{}", "[]",
        #"{"version":1}"#,
        #"{"version":2,"book":{"pinned":[],"recent":[]}}"#,
        #"{"version":0,"book":{"pinned":[],"recent":[]}}"#,
        #"{"version":2,"something":"new"}"#,
    ]

    @Test(arguments: unreadable)
    func aDamagedOrNewerFileIsSetAside(content: String) async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "places.json")
        let aside = directory.appending(path: "places.json.damaged")
        try Data("earlier".utf8).write(to: aside)
        try Data(content.utf8).write(to: file)

        #expect(await PlaceStore(file: file).load() == PlaceBook())
        #expect(!FileManager.default.fileExists(atPath: file.path))
        #expect(try Data(contentsOf: aside) == Data(content.utf8))
    }

    /// A widget looks at the file from another process and must leave it as it is.
    @Test(arguments: unreadable)
    func peekingChangesNothing(content: String) throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "places.json")
        try Data(content.utf8).write(to: file)

        #expect(PlaceStore.peek(at: file) == nil)
        #expect(try Data(contentsOf: file) == Data(content.utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == ["places.json"])
    }

    @Test func peekingReadsWhatWasSavedAndMakesNoFile() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "places.json")
        #expect(PlaceStore.peek(at: file) == PlaceBook())
        #expect(!FileManager.default.fileExists(atPath: directory.path))
        try await PlaceStore(file: file).save(try book())
        #expect(PlaceStore.peek(at: file) == (try book()))
        // A folder in the file's place stands for a file that cannot be opened.
        #expect(PlaceStore.peek(at: directory) == nil)
    }

    @Test func savingWithoutLoadingDoesNotWriteOverADamagedFile() async throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "places.json")
        try Data("rubbish".utf8).write(to: file)

        try await PlaceStore(file: file).save(try book())

        #expect(try Data(contentsOf: directory.appending(path: "places.json.damaged")) == Data("rubbish".utf8))
        #expect(await PlaceStore(file: file).load() == (try book()))
    }

    /// A folder in the file's place stands for a file that is there but cannot be opened.
    @Test func whatCannotBeOpenedIsLeftAlone() async throws {
        let file = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: file) }
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        let store = PlaceStore(file: file)

        #expect(await store.load() == PlaceBook())
        await #expect(throws: (any Error).self) { try await store.save(PlaceBook()) }
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: file.path + ".damaged"))
    }

    @Test func afterAFailedLoadNothingIsSavedUntilTheFileWasRead() async throws {
        let file = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: file) }
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)
        let store = PlaceStore(file: file)
        #expect(await store.load() == PlaceBook())

        // The file can be opened again, as after unlocking the device.
        try FileManager.default.removeItem(at: file)
        try await PlaceStore(file: file).save(try book())
        await #expect(throws: (any Error).self) { try await store.save(PlaceBook()) }

        #expect(await store.load() == (try book()))
        try await store.save(PlaceBook())
        #expect(await store.load() == PlaceBook())
    }

    @Test func aFileCannotBringInWhatTheRulesForbid() throws {
        let here = Place(kind: .here(near: nil), coordinate: try coordinate())
        struct Raw: Encodable {
            let pinned: [Place]
            let recent: [PlaceBook.Recent]
        }
        let raw = Raw(
            pinned: [here, try place(1), try place(1)],
            recent: [
                .init(place: try place(2), lastUsed: start),
                .init(place: here, lastUsed: start),
                .init(place: try place(1), lastUsed: start),
                .init(place: try place(3), lastUsed: start + 1),
                .init(place: try place(2), lastUsed: start - 1),
            ])
        let book = try JSONDecoder().decode(PlaceBook.self, from: JSONEncoder().encode(raw))
        #expect(book.pinned.map(\.id) == ["town-1"])
        #expect(book.recent.map(\.place.id) == ["town-3", "town-2"])
        #expect(book.recent.last?.lastUsed == start)
    }
}
