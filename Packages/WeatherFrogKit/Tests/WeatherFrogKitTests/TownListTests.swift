import Foundation
import SQLite3
import Testing
@testable import WeatherFrogKit

private let czech = Locale.Language(identifier: "cs-CZ")
private let english = Locale.Language(identifier: "en-GB")

struct NameKeyTests {
    @Test(arguments: [
        ("Praha", "praha"),
        ("České Budějovice", "ceske budejovice"),
        ("Łódź", "lodz"),
        ("St. John's", "st john s"),
        ("L’Aquila", "l aquila"),
        ("  Frýdek-Místek! ", "frydek mistek"),
        ("Øster Ærø", "oster aero"),
        ("STRAẞE Straße", "strasse strasse"),
        ("Đà Nẵng", "da nang"),
        ("Iğdır İzmir", "igdir izmir"),
        ("Œiras Þórshöfn", "oeiras thorshofn"),
        ("", ""),
        ("%_'\"; --", ""),
    ])
    func folds(text: String, key: String) {
        #expect(NameKey.fold(text) == key)
    }

    @Test(arguments: [("a", "b"), ("praha", "prahb"), ("東", "杲")])
    func upperBoundIsBelowTheNextPrefix(prefix: String, next: String) {
        #expect(Array(TownList.upperBound(of: prefix).utf8).lexicographicallyPrecedes(Array(next.utf8)))
    }

    @Test(arguments: ["a", "praha", "z", "東", "𠀋"])
    func upperBoundIsAboveEveryLongerKey(prefix: String) {
        let bound = Array(TownList.upperBound(of: prefix).utf8)
        for longer in [prefix, prefix + "a", prefix + "zzzz", prefix + "\u{FF5A}", prefix + "\u{3134A}"] {
            #expect(Array(longer.utf8).lexicographicallyPrecedes(bound), "\(longer)")
        }
    }
}

struct TownSearchTests {
    let list: TownList

    init() throws {
        list = try TownList()
    }

    @Test(arguments: [
        ("praha", "Prague"), ("Praha", "Prague"), ("PRAG", "Prague"),
        ("Vídeň", "Vienna"), ("viden", "Vienna"), ("wien", "Vienna"),
        ("Mnichov", "Munich"), ("Łódź", "Łódź"), ("lodz", "Łódź"),
        ("St. John's", "St. John's"), ("L'Aquila", "L’Aquila"),
    ])
    func findsFirst(text: String, name: String) async throws {
        let found = try await list.towns(matching: text)
        #expect(found.first.map { NameKey.fold($0.name) } == NameKey.fold(name), "\(found.prefix(3).map(\.name))")
    }

    @Test func namesFollowTheLanguage() async throws {
        let munich = try #require(try await list.towns(matching: "Mnichov").first)
        #expect(munich.name(in: czech) == "Mnichov")
        #expect(munich.name(in: english) == "Munich")
        #expect(munich.region(in: english) == "Bavaria")
        #expect(munich.region(in: czech) == "Bavorsko")
        #expect(munich.countryCode == "DE")
        #expect(munich.timeZoneIdentifier == "Europe/Berlin")
        #expect(munich.population > 1_000_000)
        #expect(munich.coordinate == Coordinate(latitude: 48.14, longitude: 11.58))
    }

    @Test(arguments: [("Praha", "Praha", "Prague"), ("Plzen", "Plzeň", "Pilsen")])
    func czechTownsKnownByAnEnglishNameAreCzechInCzech(text: String, inCzech: String, inEnglish: String) async throws {
        let town = try #require(try await list.towns(matching: text).first)
        #expect(town.name(in: czech) == inCzech)
        #expect(town.name(in: english) == inEnglish)
    }

    /// GeoNames has these wrong. `Tools/towns/build.py` corrects them, also in later versions of the data.
    @Test(arguments: [("Osvětim", "Osvětim"), ("Sofie", "Sofie"), ("Adiyaman", "Adıyaman"), ("Kočevje", "Kočevje")])
    func wrongCzechNamesAreCorrected(text: String, inCzech: String) async throws {
        let town = try #require(try await list.towns(matching: text).first)
        #expect(town.name(in: czech) == inCzech)
    }

    /// East Jerusalem is "Östra Jerusalem" in Swedish, and Trabzon "Trebisonda" in Italian.
    @Test(arguments: [("ostr", "Ostrava"), ("ost", "Ostrava"), ("treb", "Třebíč"), ("jih", "Jihlava")])
    func aTownsOwnNameComesBeforeAForeignOne(text: String, name: String) async throws {
        let found = try await list.towns(matching: text)
        let own = try #require(found.firstIndex { $0.name == name && $0.countryCode == "CZ" })
        let isOwn = found.map { town in
            [town.name, town.czechName].compactMap(\.self).map(NameKey.fold)
                .contains { $0.hasPrefix(text) || $0.contains(" " + text) }
        }
        #expect(isOwn.prefix(own).allSatisfy { $0 }, "\(found.prefix(own).map(\.name))")
    }

    /// The whole name in any language is no guess any more.
    @Test(arguments: [("Wien", "Vienna"), ("München", "Munich"), ("Leipzig", "Leipzig"), ("Lipsko", "Leipzig"),
                      ("Praga", "Prague"), ("Dresde", "Dresden"), ("Firenze", "Florence")])
    func theWholeNameAbroadFindsItsTownFirst(text: String, name: String) async throws {
        #expect(try await list.towns(matching: text).first?.name == name)
    }

    /// The beginning of a foreign name still finds its town where few others begin so.
    @Test(arguments: [("Warsz", "Warsaw"), ("Firenz", "Florence"), ("Wrocla", "Wrocław"), ("Wie", "Vienna")])
    func aForeignNameStillFindsItsTown(text: String, name: String) async throws {
        #expect(try await list.towns(matching: text).contains { $0.name == name })
    }

    /// A big city stays before small towns that begin so.
    @Test(arguments: [("Münch", "Munich"), ("Nürnb", "Nuremberg")])
    func aBigCityIsFirstByItsForeignName(text: String, name: String) async throws {
        #expect(try await list.towns(matching: text).first?.name == name)
    }

    /// Cologne is "Kolín nad Rýnem" in Czech, and a village in Slovakia is called Jablonec.
    @Test(arguments: [("Kolín", "Kolín"), ("Jablonec", "Jablonec nad Nisou")])
    func theWholeNameWeighsAsMuchAsItShould(text: String, name: String) async throws {
        #expect(try await list.towns(matching: text).first?.name == name)
    }

    /// Hundreds of towns begin so, and many are bigger.
    @Test func aSmallTownIsInTheListByItsWholeName() async throws {
        #expect(try await list.towns(matching: "Bor").contains { $0.name == "Bor" && $0.countryCode == "CZ" })
    }

    @Test func aLaterWordFindsTheTown() async throws {
        let found = try await list.towns(matching: "budejovice")
        #expect(found.first?.name == "České Budějovice")
    }

    /// New Orleans has "orleans" as a later word only, so it must not count as the exact name.
    @Test func aLaterWordIsNotAnExactMatch() async throws {
        let found = try await list.towns(matching: "Orleans")
        let french = try #require(found.firstIndex { $0.countryCode == "FR" && $0.name == "Orléans" })
        let american = try #require(found.firstIndex { $0.name == "New Orleans" })
        #expect(french < american)
    }

    @Test func townsWithOneNameDifferByRegion() async throws {
        let found = try await list.towns(matching: "Springfield", limit: 40)
            .filter { $0.name == "Springfield" && $0.countryCode == "US" }
        #expect(found.count >= 2)
        #expect(Set(found.compactMap(\.region)).count >= 2)
    }

    @Test(arguments: ["", "   ", "...", "%", "'", "_-"])
    func nothingToSearchForFindsNothing(text: String) async throws {
        #expect(try await list.towns(matching: text).isEmpty)
    }

    @Test(arguments: ["praha%", "praha'", "\"praha\" --", "praha;"])
    func punctuationIsNotPartOfTheSearch(text: String) async throws {
        #expect(try await list.towns(matching: text) == (try await list.towns(matching: "praha")))
    }

    @Test(arguments: [("a", 20), ("s", 5), ("new york", 3)])
    func eachTownOnceAndNoMoreThanAsked(text: String, limit: Int) async throws {
        let found = try await list.towns(matching: text, limit: limit)
        #expect(found.count == limit)
        #expect(Set(found.map(\.id)).count == found.count)
    }

    @Test func noLimitNoTowns() async throws {
        #expect(try await list.towns(matching: "praha", limit: 0).isEmpty)
    }

    @Test func theBiggestTownsAreFoundByTheirFullName() async throws {
        let biggest = try await list.biggestTowns(300)
        #expect(biggest.count == 300)
        for town in biggest {
            let found = try await list.towns(matching: town.name)
            #expect(found.contains { $0.id == town.id }, "\(town.name), \(town.countryCode)")
        }
    }

    @Test func aMissingOrWrongFileIsAnError() throws {
        let file = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(throws: TownListError.self) { _ = try TownList(url: file) }
        try Data("not a database".utf8).write(to: file)
        #expect(throws: TownListError.self) { _ = try TownList(url: file) }
    }

    @Test func aPathWithSpecialCharactersOpens() async throws {
        let directory = temporaryDirectory().appending(path: "a b?c#d%e", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let copy = directory.appending(path: "Towns.sqlite")
        try FileManager.default.copyItem(at: try bundledFile(), to: copy)
        #expect(try await TownList(url: copy).towns(matching: "praha").first?.name == "Prague")
    }
}

struct NearestTownTests {
    let list: TownList

    init() throws {
        list = try TownList()
    }

    @Test(arguments: [
        (50.10, 14.39, "Prague"),     // Dejvice, inside the city
        (49.99, 14.65, "Říčany"),     // a town next to the city keeps its name
        (50.09, 14.42, "Prague"),
        (78.22, 15.65, "Longyearbyen"),
        (78.90, 16.00, "Longyearbyen"),
    ])
    func namesAPointAfterTheTown(latitude: Double, longitude: Double, name: String) async throws {
        #expect(try await list.nearestTown(latitude: latitude, longitude: longitude)?.name == name)
    }

    /// Near the pole every longitude is within reach, the far side of the Earth too.
    @Test func reachesOverThePole() async throws {
        let town = try await list.nearestTown(latitude: 89, longitude: -165, within: 1500)
        #expect(town?.name == "Longyearbyen")
    }

    @Test(arguments: [(30.0, -40.0), (89.9, 0.0), (-90.0, 180.0)])
    func nothingWithinReach(latitude: Double, longitude: Double) async throws {
        #expect(try await list.nearestTown(latitude: latitude, longitude: longitude) == nil)
    }

    /// Fiji lies on both sides of the date line, and its towns are all west of it.
    @Test(arguments: [179.999, -179.999, -179.5])
    func reachesAcrossTheDateLine(longitude: Double) async throws {
        let town = try #require(try await list.nearestTown(latitude: -16.8, longitude: longitude, within: 200))
        #expect(town.countryCode == "FJ")
        #expect(town.longitude > 0)
    }

    @Test func theDistanceLimitsTheAnswer() async throws {
        #expect(try await list.nearestTown(latitude: 78.90, longitude: 16.00, within: 10) == nil)
        #expect(try await list.nearestTown(latitude: 50.09, longitude: 14.42, within: -1) == nil)
    }

    @Test(arguments: [
        (Double.nan, 0.0), (0.0, Double.infinity), (91.0, 0.0), (0.0, 181.0), (-90.5, 0.0),
    ])
    func invalidNumbersFindNothing(latitude: Double, longitude: Double) async throws {
        #expect(try await list.nearestTown(latitude: latitude, longitude: longitude) == nil)
    }
}

/// Checks on the bundled file itself.
struct TownFileTests {
    @Test func everyNameIsAmongItsKeysAsFoldedHere() throws {
        // Fails when NameKey.swift and build.py stop folding alike.
        var keys: [Int: Set<String>] = [:]
        try rows("SELECT town, key FROM keys") { row in
            keys[Int(sqlite3_column_int64(row, 0)), default: []].insert(text(row, 1))
        }
        var checked = 0
        var missing: [String] = []
        try rows("SELECT id, name, name_cs FROM towns") { row in
            let found = keys[Int(sqlite3_column_int64(row, 0))] ?? []
            for name in [text(row, 1), text(row, 2)] {
                let key = NameKey.fold(name)
                if !key.isEmpty, !found.contains(key) { missing.append(name) }
            }
            checked += 1
        }
        #expect(missing.isEmpty, "\(missing.count) names, such as \(missing.prefix(10))")
        #expect(checked > 170_000)
    }

    @Test func everyTimeZoneIsKnownHere() throws {
        var unknown: [String] = []
        var count = 0
        try rows("SELECT name FROM zones") { row in
            count += 1
            if TimeZone(identifier: text(row, 0)) == nil { unknown.append(text(row, 0)) }
        }
        #expect(unknown.isEmpty)
        #expect(count > 300)
    }

    private func text(_ row: OpaquePointer, _ column: Int32) -> String {
        sqlite3_column_text(row, column).map { String(cString: $0) } ?? ""
    }

    private func rows(_ sql: String, row: (OpaquePointer) -> Void) throws {
        var database: OpaquePointer?
        var statement: OpaquePointer?
        defer {
            sqlite3_finalize(statement)
            sqlite3_close(database)
        }
        let address = try bundledFile().absoluteString + "?immutable=1"
        try #require(sqlite3_open_v2(address, &database, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK)
        try #require(sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK)
        let prepared = try #require(statement)
        while sqlite3_step(prepared) == SQLITE_ROW { row(prepared) }
    }
}

/// The list in the sources, the same file that is built into the library.
private func bundledFile() throws -> URL {
    URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Sources/WeatherFrogKit/Resources/Towns.sqlite")
}
