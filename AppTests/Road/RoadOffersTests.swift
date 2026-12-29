import Foundation
import Testing
import WeatherFrogKit

private func town(_ place: Place) -> Town? {
    if case .town(let town) = place.kind { town } else { nil }
}

struct RoadOffersTests {
    private let state = RoadPageState(places: RoadSamples.places, now: RoadSamples.now)
    private let hits = RoadSamples.places.compactMap(town).compactMap { TownHit($0) }

    private func offers(
        _ state: RoadPageState, typing: RoadPageState.End? = nil, words: String = "", answer: TownAnswer? = nil
    ) -> RoadOffers {
        RoadOffers(state, typing: typing, words: words, answer: answer)
    }

    @Test func atRestThePlacesAreDestinations() {
        let offers = offers(state)
        #expect(offers.end == .to && !offers.hasHere && !offers.areFound)
        #expect(offers.places.map(\.end) == RoadSamples.places.map(RoadEnd.place))
        #expect(offers.places.allSatisfy { $0.area == nil } && offers.best == nil)
    }

    @Test(arguments: ["", "  ", "br"])
    func myLocationIsOfferedForTheStartAlone(_ words: String) {
        #expect(offers(state, typing: .from, words: words).hasHere)
        #expect(!offers(state, typing: .to, words: words).hasHere)
    }

    @Test func theOtherEndIsNotOfferedAgain() throws {
        var state = state
        let first = try #require(RoadSamples.places.first)
        state.to = .place(first)
        #expect(offers(state, typing: .from).places.count == 2)
        // Its own end is, so that one can go back to it.
        #expect(offers(state, typing: .to).places.count == 3)
        #expect(offers(state, typing: .from, words: "x", answer: .found(hits)).places.map(\.id)
            == hits.dropFirst().map(\.id))
        state.from = .place(first)
        state.to = nil
        #expect(offers(state).places.count == 2)
    }

    @Test func whatWasFoundStandsInThePlaceOfThePlaces() {
        let found = offers(state, typing: .to, words: "x", answer: .found(hits))
        #expect(found.areFound && found.places.map(\.id) == hits.map(\.id))
        #expect(found.places.allSatisfy { $0.area?.isEmpty == false } && found.sentence == nil)
        // As long as there is no answer, nothing.
        let waiting = offers(state, typing: .to, words: "x")
        #expect(waiting.places.isEmpty && waiting.sentence == nil && waiting.best == nil)
    }

    @Test func returnTakesTheFirstTownAndNeverMyLocation() {
        #expect(offers(state, typing: .from, words: "x", answer: .found(hits)).best == .place(hits[0].place))
        #expect(offers(state, typing: .from).best == nil)
        #expect(offers(state, typing: .from, words: "x", answer: .nothing).best == nil)
    }

    @Test func whyThereAreNoTowns() throws {
        #expect(offers(state, typing: .to, words: "x", answer: .nothing).sentence == TownAnswer.nothing.sentence)
        #expect(offers(state, typing: .to, words: "x", answer: .unread).sentence == TownAnswer.unread.sentence)
        var state = state
        let hit = try #require(hits.first)
        state.to = .place(hit.place)
        let offers = offers(state, typing: .from, words: "x", answer: .found([hit]))
        #expect(offers.places.isEmpty && offers.sentence != nil)
        #expect(offers.sentence != TownAnswer.nothing.sentence)
    }

    @Test func placesOfOneNameSayWhereTheyAre() throws {
        let town = try #require(RoadSamples.places.first.flatMap(town))
        let other = Town(
            id: 1, name: town.name, czechName: town.czechName, region: nil, czechRegion: nil, countryCode: "CZ",
            latitude: 50, longitude: 14, timeZoneIdentifier: "Europe/Prague", population: 1)
        var state = state
        state.places.append(try #require(Place(town: other)))
        #expect(offers(state).places.map { $0.area != nil } == [true, false, false, true])
    }

    @Test func theSheetGoesUpForAFieldAndBackToWhereItIsAsked() {
        var state = state
        #expect(state.rest(typing: .from) == .typing && state.rest(typing: nil) == .start)
        // The search has begun with what was chosen in the field.
        state.rest = .low
        #expect(state.rest(typing: nil) == .low && state.field == nil)
        state.rest = .typing
        #expect(state.rest(typing: nil) == .start && state.field == .to)
        state.from = nil
        #expect(state.field == .from)
    }
}
