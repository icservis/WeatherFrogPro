import Foundation
import Testing
import WeatherFrogKit

/// When the widgets are told, and that it is not more often than it helps.
@MainActor
final class WidgetTellerTests {
    private let suite = "teller-\(UUID().uuidString)"
    private let defaults: UserDefaults
    private var units = UnitChoices()
    private var count = 0
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    isolated deinit {
        defaults.removePersistentDomain(forName: suite)
    }

    /// Waits for `tellNow`, unless a delay is given.
    private func teller(delay: Duration = .seconds(3600)) -> WidgetTeller {
        WidgetTeller(units: { self.units }, defaults: defaults, delay: delay) { self.count += 1 }
    }

    private func town(_ id: Int) throws -> Place {
        try #require(Place(town: Town(
            id: id, name: "\(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1)))
    }

    private func here(_ longitude: Double) throws -> Place {
        Place(kind: .here(near: nil), coordinate: try #require(Coordinate(latitude: 50, longitude: longitude)))
    }

    /// Two pinned places, one of them with a name of its own, and two recent ones.
    private func book(pin: UUID = UUID()) throws -> PlaceBook {
        var book = PlaceBook()
        book.pin(try town(1))
        book.pin(Place(
            kind: .pin(id: pin, name: "Cottage", near: nil),
            coordinate: try #require(Coordinate(latitude: 49, longitude: 14))))
        book.use(try town(3), at: start)
        book.use(try town(4), at: start + 1)
        return book
    }

    @Test func everyChangeOfThePlacesIsToldOnce() throws {
        let pin = UUID()
        var book = try book(pin: pin)
        let teller = teller()
        teller.hear(book)
        teller.tellNow()
        #expect(count == 1)

        let changes: [(inout PlaceBook) throws -> Void] = [
            { $0.pin(try self.town(5)) }, { $0.remove(try self.town(5)) }, { $0.rename(pin: pin, to: "Hut") },
            { $0.movePinned(fromOffsets: [1], toOffset: 0) }, { $0.locate(try self.here(14), at: self.start) },
            { $0.locate(try self.here(15), at: self.start) }, { $0.forgetHere() },
        ]
        for (index, change) in changes.enumerated() {
            try change(&book)
            teller.hear(book)
            teller.tellNow()
            #expect(count == index + 2)
            teller.hear(book)
            teller.tellNow()
            #expect(count == index + 2)
        }
    }

    @Test func whatNoWidgetShowsIsNotTold() throws {
        var book = try book()
        book.locate(try here(14), at: start)
        let teller = teller()
        teller.hear(book)
        teller.tellNow()

        // Found again where it was, and a recent place looked at again.
        book.locate(try here(14), at: start + 900)
        book.use(try town(3), at: start + 900)
        teller.hear(book)
        teller.tellNow()
        #expect(count == 1)
    }

    /// Without pinned places a widget without a choice shows the recent place that was looked at last.
    @Test func anotherFirstRecentPlaceIsTold() throws {
        var book = PlaceBook()
        book.use(try town(3), at: start)
        book.use(try town(4), at: start + 1)
        let teller = teller()
        teller.hear(book)
        teller.tellNow()
        book.use(try town(3), at: start + 2)
        teller.hear(book)
        teller.tellNow()
        #expect(count == 2)
    }

    @Test func unitsAreToldWhenTheyChange() throws {
        let teller = teller()
        teller.hear(try book(pin: UUID()))
        teller.tellNow()
        teller.hearUnits()
        teller.tellNow()
        #expect(count == 1)
        units.temperature = .fahrenheit
        teller.hearUnits()
        teller.tellNow()
        #expect(count == 2)
    }

    @Test func aNewForecastIsToldForAPlaceOfTheBook() throws {
        let teller = teller()
        let place = try town(1)
        // It may come before the book is read.
        teller.hearForecast(at: place.coordinate)
        teller.tellNow()
        #expect(count == 0)
        teller.hear(try book())
        teller.tellNow()
        #expect(count == 1)
        teller.tellNow()
        #expect(count == 1)

        teller.hearForecast(at: place.coordinate)
        teller.tellNow()
        #expect(count == 2)
        teller.hearForecast(at: try town(9).coordinate)
        teller.tellNow()
        #expect(count == 2)
    }

    /// Also over a launch. A change that was not told any more is told by the next one.
    @Test func theNextLaunchTellsOnlyWhatIsNew() throws {
        var book = try book()
        let first = teller()
        first.hear(book)
        first.tellNow()
        let second = teller()
        second.hear(book)
        second.tellNow()
        #expect(count == 1)

        book.pin(try town(5))
        second.hear(book)
        let third = teller()
        third.hear(book)
        third.tellNow()
        #expect(count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func severalChangesWithinAMomentAreToldTogether() async throws {
        let teller = teller(delay: .milliseconds(200))
        var book = try book()
        teller.hear(book)
        book.pin(try town(5))
        teller.hear(book)
        teller.hearForecast(at: try town(5).coordinate)
        units.wind = .knots
        teller.hearUnits()
        #expect(count == 0)
        while count == 0 { try await Task.sleep(for: .milliseconds(20)) }
        try await Task.sleep(for: .milliseconds(400))
        #expect(count == 1)
    }

    /// The model reports what is in the file, because that is what a widget reads.
    @Test(.timeLimit(.minutes(1)))
    func thePlacesAreReportedOnceTheyAreWritten() async throws {
        let file = URL.temporaryDirectory.appending(path: "\(suite).json", directoryHint: .notDirectory)
        defer { try? FileManager.default.removeItem(at: file) }
        let places = PlacesModel(store: PlaceStore(file: file), sample: try book())
        let (reports, reporter) = AsyncStream.makeStream(of: Bool.self)
        places.onStored = { reporter.yield(PlaceStore.peek(at: file) == $0) }
        var report = reports.makeAsyncIterator()
        #expect(await report.next() == true)
        places.pin(try town(5))
        #expect(await report.next() == true)

        let next = PlacesModel(store: PlaceStore(file: file))
        next.onStored = { reporter.yield($0 == places.book) }
        #expect(await report.next() == true)
    }

    @Test func unitsChosenBeforeAreCopiedButNotOverNewerOnes() {
        defaults.set(WindChoice.knots.rawValue, forKey: UnitKey.wind)
        let own = [
            UnitKey.temperature: TemperatureChoice.fahrenheit.rawValue, UnitKey.wind: WindChoice.milesPerHour.rawValue,
            "frogSounds": "other settings stay where they are",
        ]
        UnitChoices.takeOver(own, in: defaults)
        #expect(UnitChoices(storedIn: defaults) == UnitChoices(temperature: .fahrenheit, wind: .knots))
        #expect(defaults.persistentDomain(forName: suite)?.count == 2)
    }

    /// What the settings write through the shared instance is noticed.
    @Test func aChoiceInTheSharedSettingsIsNoticed() async throws {
        var changes = 0
        let observer = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: defaults, queue: .main
        ) { _ in
            MainActor.assumeIsolated { changes += 1 }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        defaults.set("knots", forKey: UnitKey.wind)
        while changes == 0 { await Task.yield() }
        #expect(changes == 1)
    }
}
