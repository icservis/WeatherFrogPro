import Foundation
import Testing
@testable import WeatherFrogKit

private let british = Locale(identifier: "en_GB")

private let town = Town(
    id: 1, name: "Pec pod Sněžkou", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
    latitude: 50.69, longitude: 15.73, timeZoneIdentifier: "Europe/Prague", population: 600)

private func coordinate(_ latitude: Double, _ longitude: Double) -> Coordinate {
    Coordinate(latitude: latitude, longitude: longitude)!
}

struct PinNameTests {
    @Test func coordinatesAsText() {
        #expect(coordinate(48.21, 16.37).text(locale: british) == "48.21° N, 16.37° E")
        #expect(coordinate(-33.9, -70.65).text(locale: british) == "33.90° S, 70.65° W")
        #expect(coordinate(48.21, 16.37).text(locale: Locale(identifier: "cs_CZ")) == "48,21° N, 16,37° E")
    }

    @Test func aPinIsNamedAfterTheTownItIsNear() {
        let pin = Place(kind: .pin(id: UUID(), name: nil, near: town), coordinate: coordinate(50.7, 15.7))
        #expect(pin.unnamedPinName(locale: british) == "Near Pec pod Sněžkou")
    }

    @Test func withoutATownAPinIsNamedByItsCoordinates() {
        let pin = Place(kind: .pin(id: UUID(), name: nil, near: nil), coordinate: coordinate(30, -40))
        #expect(pin.unnamedPinName(locale: british) == "30.00° N, 40.00° W")
    }

    @Test func ownNamesAreTrimmedAndShortened() {
        #expect(Place.ownName("  Cottage \n") == "Cottage")
        #expect(Place.ownName("   ") == nil)
        #expect(Place.ownName(String(repeating: "a", count: 90))?.count == 60)
    }
}

struct CurrentLocationTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private let here = Place(kind: .here(near: town), coordinate: coordinate(50.69, 15.73))

    @Test(arguments: [(0.0, false), (899, false), (900, true), (-60, true)])
    func askedAgainAfterAQuarterOfAnHour(age: Double, isOld: Bool) {
        var book = PlaceBook()
        book.locate(here, at: start)
        #expect(book.isHereOld(at: start.addingTimeInterval(age)) == isOld)
    }

    @Test func noLocationIsAnOldOne() {
        #expect(PlaceBook().isHereOld(at: start))
    }

    @Test func itIsKeptApartFromTheLists() throws {
        var book = PlaceBook()
        book.locate(here, at: start)
        book.pin(here)
        book.use(here, at: start)
        #expect(book.pinned.isEmpty && book.recent.isEmpty)
        #expect(book.place(withID: Place.hereID) == here)
        book.forgetOld(at: start.addingTimeInterval(100 * 3600))
        let read = try JSONDecoder().decode(PlaceBook.self, from: JSONEncoder().encode(book))
        #expect(read == book)
        book.forgetHere()
        #expect(book.place(withID: Place.hereID) == nil)
    }

    @Test func onlyACurrentLocationIsTaken() {
        var book = PlaceBook()
        book.locate(Place(town: town)!, at: start)
        #expect(book.here == nil)
    }

    @Test func theNewerOneWinsWhenBooksAreAdded() {
        var old = PlaceBook(), new = PlaceBook()
        old.locate(here, at: start)
        new.locate(here, at: start.addingTimeInterval(60))
        old.add(new)
        #expect(old.here == new.here)
    }

    @Test func aBookSavedBeforeStillReads() throws {
        let book = try JSONDecoder().decode(PlaceBook.self, from: Data(#"{"pinned":[],"recent":[]}"#.utf8))
        #expect(book.here == nil)
    }
}

struct CityPartTests {
    @Test func aTownSavedBeforeStillReads() throws {
        let saved = try JSONEncoder().encode(town)
        #expect(!String(decoding: saved, as: UTF8.self).contains("partOfCity"))
        #expect(try JSONDecoder().decode(Town.self, from: saved) == town)
    }

    @Test func theListTellsPartsOfACity() async throws {
        let found = try await TownList().towns(matching: "Downtown Brooklyn")
        #expect(found.first?.isPartOfCity == true)
        let whole = try await TownList().towns(matching: "Brooklyn")
        #expect(whole.first?.isPartOfCity == false)
    }
}
