import Foundation
import Testing
import WeatherFrogKit

@MainActor
struct PlaceUndoTests {
    private func town(_ id: Int) throws -> Place {
        try #require(Place(town: Town(
            id: id, name: "\(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1)))
    }

    private func places(_ book: PlaceBook) -> PlacesModel {
        let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json", directoryHint: .notDirectory)
        return PlacesModel(store: PlaceStore(file: file), sample: book)
    }

    @Test func aRemovedPinComesBackToItsPlaceAndGoesAgain() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2), town(3)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()

        places.remove(towns[1], undo: undo)
        #expect(places.book.pinned.map(\.id) == [towns[0].id, towns[2].id])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == towns.map(\.id))
        undo.redo()
        #expect(places.book.pinned.map(\.id) == [towns[0].id, towns[2].id])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == towns.map(\.id))
    }

    /// Each one is taken off by itself, as the turns of the run loop part them.
    @Test func twoRemovedPlacesComeBackOneByOne() async throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2), town(3)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()
        places.remove(towns[0], undo: undo)
        try await Task.sleep(for: .milliseconds(50))
        places.remove(towns[1], undo: undo)
        try await Task.sleep(for: .milliseconds(50))
        undo.undo()
        #expect(places.book.pinned.map(\.id) == [towns[1].id, towns[2].id])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == towns.map(\.id))
    }

    @Test func theLastPinComesBackToTheEnd() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()
        places.remove(towns[1], undo: undo)
        undo.undo()
        #expect(places.book.pinned.map(\.id) == towns.map(\.id))
    }

    @Test func aRemovedRecentPlaceComesBackAsOldAsItWas() throws {
        var book = PlaceBook()
        let (new, old) = (try town(1), try town(2))
        book.use(new, at: .now)
        book.use(old, at: .now.addingTimeInterval(-3600))
        let places = places(book)
        let undo = UndoManager()
        places.remove(old, undo: undo)
        #expect(places.book.recent.map(\.place.id) == [new.id])
        undo.undo()
        #expect(places.book.recent.map(\.place.id) == [new.id, old.id])
        #expect(places.book.pinned.isEmpty)
    }

    /// It was pinned again in the meantime, perhaps from the search.
    @Test func aPlaceThatIsBackAlreadyStaysAsItIs() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()
        places.remove(towns[0], undo: undo)
        places.pin(towns[0])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == [towns[1].id, towns[0].id])
    }
}
