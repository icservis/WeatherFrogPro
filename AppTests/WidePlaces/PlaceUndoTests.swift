import Foundation
import Testing
import WeatherFrogKit

@MainActor
struct PlaceUndoTests {
    /// With its list open.
    private let window = {
        let window = WindowState()
        window.page = .places
        return window
    }()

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

        places.remove(towns[1], in: window, undo: undo)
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
        places.remove(towns[0], in: window, undo: undo)
        try await Task.sleep(for: .milliseconds(50))
        places.remove(towns[1], in: window, undo: undo)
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
        places.remove(towns[1], in: window, undo: undo)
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
        places.remove(old, in: window, undo: undo)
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
        places.remove(towns[0], in: window, undo: undo)
        places.pin(towns[0])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == [towns[1].id, towns[0].id])
    }

    // MARK: The button on the list

    @Test func theListOffersThePlaceThatWasRemovedLast() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2), town(3)]
        for place in towns { book.pin(place) }
        let places = places(book)
        #expect(places.removed(in: window) == nil)
        places.apply(.remove, to: towns[0], in: window, undo: nil)
        places.apply(.remove, to: towns[1], in: window, undo: nil)
        let removed = try #require(places.removed(in: window))
        #expect(removed.place.id == towns[1].id)
        places.bringBack(removed, undo: nil)
        #expect(places.book.pinned.map(\.id) == [towns[1].id, towns[2].id])
        #expect(places.removed(in: window) == nil)
    }

    /// The button and the system's undo never bring back the same place, and the one goes on where the other was.
    @Test func theSystemGoesOnWithThePlaceBefore() async throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2), town(3)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()
        places.remove(towns[0], in: window, undo: undo)
        try await Task.sleep(for: .milliseconds(50))
        places.remove(towns[1], in: window, undo: undo)
        try await Task.sleep(for: .milliseconds(50))
        places.bringBack(try #require(places.removed(in: window)), undo: undo)
        #expect(places.book.pinned.map(\.id) == [towns[1].id, towns[2].id])
        undo.undo()
        #expect(places.book.pinned.map(\.id) == towns.map(\.id))
        #expect(!undo.canUndo)
    }

    @Test func aPlaceThatIsBackIsNotOffered() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2)]
        for place in towns { book.pin(place) }
        let places = places(book)
        let undo = UndoManager()
        places.remove(towns[0], in: window, undo: undo)
        #expect(places.removed(in: window) != nil)
        undo.undo()
        #expect(places.removed(in: window) == nil)
        undo.redo()
        #expect(places.removed(in: window)?.place.id == towns[0].id)
        undo.undo()
        window.page = .today
        undo.redo()
        #expect(places.book.pinned.map(\.id) == [towns[1].id] && window.removed == nil)
    }

    @Test(arguments: [PageLayout.phone, .column, .places])
    func theOfferEndsWithTheList(_ layout: PageLayout) throws {
        let town = try town(1)
        func remove() {
            window.page = .today
            window.arrange(layout)
            if !window.showsPlaces { window.togglePlaces() }
            window.removed = RemovedPlace(place: town, book: PlaceBook())
        }
        window.arrange(layout)
        remove()
        window.togglePlaces()
        #expect(window.removed == nil)
        remove()
        window.isFinding = true
        #expect(window.removed == nil)
        window.isFinding = false
        // Beside the list the page may change.
        remove()
        window.page = .chart
        #expect((window.removed != nil) == (layout == .places))
        // A window that gets wider keeps its list.
        remove()
        window.arrange(.places)
        #expect(window.removed != nil)
        // One that gets narrower loses it.
        window.arrange(.column)
        #expect(!window.showsPlaces && window.removed == nil)
    }

    /// The page of a phone would else go with its last place, and the way back with it.
    @Test func theListStaysWhileItsOnlyPlaceCanComeBack() throws {
        var book = PlaceBook()
        let town = try town(1)
        book.pin(town)
        let places = places(book)
        #expect(places.hasPage(in: window))
        places.remove(town, in: window, undo: nil)
        #expect(places.all.isEmpty && places.hasPage(in: window))
        // The offer ends.
        window.removed = nil
        #expect(!places.hasPage(in: window))
    }

    /// As in another window.
    @Test func withoutAnOfferAnEmptyListGoes() throws {
        var book = PlaceBook()
        let town = try town(1)
        book.pin(town)
        let places = places(book)
        places.remove(town)
        #expect(!places.hasPage(in: window))
    }
}
