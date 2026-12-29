import Foundation
import Testing
import WeatherFrogKit

/// The search for the start and the end of a drive, in the real list.
@MainActor
struct TownSearchTests {
    private let towns: TownList
    private let search: TownSearch
    private let prague = RoadFakes.prague.coordinate
    private let sydney = Coordinate(latitude: -33.87, longitude: 151.21)!

    init() throws {
        towns = try TownList()
        search = TownSearch(towns: towns)
    }

    @Test func withoutAStartTheSizeDecides() async throws {
        search.text = "br"
        try await until { search.outcome != .nothing }
        #expect(search.outcome == .found(try await towns.towns(matching: "br")))
    }

    @Test func theStartIsHeededByTheNextText() async throws {
        search.near = prague
        #expect(search.outcome == .nothing)
        search.text = "br"
        try await until { search.outcome != .nothing }
        #expect(search.outcome == .found(try await towns.towns(matching: "br", near: prague)))
    }

    /// The old result stays until the new one is there, so nothing flashes under the field.
    @Test func anotherStartSearchesAgainAndTheResultStaysMeanwhile() async throws {
        search.text = "br"
        try await until { search.outcome != .nothing }
        for start in [prague, sydney, nil] {
            let old = search.outcome
            let new = TownSearch.Outcome.found(try await towns.towns(matching: "br", near: start))
            try #require(old != new)
            search.near = start
            #expect(search.outcome == old)
            try await until { search.outcome != old }
            #expect(search.outcome == new)
        }
    }

    @Test func anOlderTextsResultGoesAtOnceWithAStartToo() async throws {
        search.near = prague
        search.text = "br"
        try await until { search.outcome != .nothing }
        search.text = "brn"
        #expect(search.outcome == .nothing)
        search.near = sydney
        #expect(search.outcome == .nothing)
        try await until { search.outcome != .nothing }
        #expect(search.outcome == .found(try await towns.towns(matching: "brn", near: sydney)))
    }

    /// Someone on the way moves all the time. Many small steps are a long way in the end.
    @Test func smallStepsSearchAgainOnlyOnceTheyAreALongWay() async throws {
        let near = try #require(Coordinate(latitude: 50.09, longitude: 14.53))
        let far = try #require(Coordinate(latitude: 50.09, longitude: 14.64))
        let first = TownSearch.Outcome.found(try await towns.towns(matching: "s", near: prague))
        // Else a search after the small step would not show.
        try #require(first != .found(try await towns.towns(matching: "s", near: near)))
        let last = TownSearch.Outcome.found(try await towns.towns(matching: "s", near: far))
        try #require(first != last)

        search.near = prague
        search.text = "s"
        try await until { search.outcome != .nothing }
        search.near = near
        try await Task.sleep(for: .milliseconds(500))
        #expect(search.outcome == first)
        search.near = far
        try await until { search.outcome != first }
        #expect(search.outcome == last)
    }

    @Test func withoutAListItFails() {
        let search = TownSearch(towns: nil)
        search.near = prague
        #expect(search.outcome == .nothing)
        search.text = "br"
        search.near = sydney
        #expect(search.outcome == .failed)
    }
}
