import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The page and its model as the window puts them together.
@MainActor
struct RoadConnectionTests {
    @MainActor private final class Page {
        var rest = RoadStage.Rest.start
        var asked = 0, closed = 0
    }

    private let roads = FakeRoadSource()
    private let clock = RoadClock()
    private let page = Page()
    private let prague = RoadFakes.prague, brno = RoadFakes.brno, tabor = RoadFakes.tabor

    private func model(
        locate: @escaping () async -> Result<Place, LocationFailure> = { .success(RoadFakes.prague) }
    ) -> RoadModel {
        let clock = clock
        let source = FakeRoadWeather(clock: clock)
        let provider = ForecastProvider(
            source: source, store: ForecastStore(directory: .temporaryDirectory.appending(path: UUID().uuidString)))
        return RoadModel(
            roads: roads, weather: RoadWeather(source: source, known: { _ in nil }, now: { clock.now }), towns: nil,
            credit: CreditModel(provider: provider, credit: .unavailable), locate: locate, now: { clock.now })
    }

    private func actions(_ model: RoadModel) -> RoadActions {
        RoadActions(
            model, rest: Binding { [page] in page.rest } set: { [page] in page.rest = $0 },
            askForLocation: { [page] in page.asked += 1 }, close: { [page] in page.closed += 1 })
    }

    private func state(_ model: RoadModel, book: PlaceBook = PlaceBook()) -> RoadPageState {
        RoadPageState(model, book: book, now: clock.now, rest: page.rest)
    }

    // MARK: From the model to the page

    @Test func thePageShowsThePlacesWithoutWhereOneIs() throws {
        var book = PlaceBook()
        book.pin(brno)
        book.use(tabor, at: .now)
        var state = state(model(), book: book)
        #expect(state.from == .here && state.to == nil && state.here == nil && state.drive == nil)
        #expect(state.places == [brno, tabor] && state.rest == .start && state.now == clock.now)
        let here = Place(kind: .here(near: nil), coordinate: prague.coordinate)
        book.locate(here, at: .now)
        state = self.state(model(), book: book)
        #expect(state.here == here && state.places == [brno, tabor])
    }

    @Test func thePageTellsHowFarTheSearchHasCome() async throws {
        let model = model(), actions = actions(model)
        await roads.hold(true)
        actions.choose(.place(prague), .from)
        #expect(page.rest == .start)
        actions.choose(.place(brno), .to)
        #expect(page.rest == .low)
        #expect(state(model).search == .finding && state(model).content(at: .low) == .search)
        await roads.hold(false)
        try await until { state(model).content(at: page.rest) == .drive }
        #expect(state(model).drive == model.drive)
    }

    // MARK: From the page to the model

    @Test func aFailureThatEndsWellNeedsNoOtherRest() async throws {
        let model = model(), actions = actions(model)
        await roads.fail(with: .offline)
        actions.choose(.place(prague), .from)
        actions.choose(.place(brno), .to)
        try await until { model.search == .failed(.offline) }
        #expect(page.rest == .low && state(model).content(at: page.rest) == .search)
        await roads.fail(with: nil)
        // The same end once more, from its field on the sheet. Without a change of the rest the page goes back to it by
        // itself once the field closes.
        actions.choose(.place(brno), .to)
        #expect(state(model).rest(typing: .to) == .typing && state(model).rest(typing: nil) == .low)
        try await until { state(model).content(at: page.rest) == .drive }
    }

    @Test func chosenWhileARoadIsLookedForOnlyTheNewOneComes() async throws {
        let model = model(), actions = actions(model)
        await roads.hold(true)
        actions.choose(.place(prague), .from)
        actions.choose(.place(brno), .to)
        try await until { await roads.asked.count == 1 }
        actions.show(.start)
        // The same one changes nothing, but the page goes back to the search.
        actions.choose(.place(brno), .to)
        #expect(page.rest == .low)
        actions.choose(.place(tabor), .to)
        await roads.hold(false)
        try await until { model.drive != nil }
        #expect(model.drive?.to == tabor && page.rest == .low)
    }

    @Test func choosingTheEndOfTheDriveAgainShowsIt() async throws {
        let (model, actions) = try await arrived()
        actions.show(.start)
        actions.choose(.place(brno), .to)
        #expect(page.rest == .low && state(model).content(at: page.rest) == .drive)
        #expect(await roads.asked.count == 1)
    }

    @Test func goingBackLeadsToTheDriveOrToTheFields() async throws {
        let (model, actions) = try await arrived()
        await roads.fail(with: .noRoad)
        actions.choose(.place(tabor), .to)
        try await until { model.search == .failed(.noRoad) }
        actions.goBack()
        #expect(page.rest == .low && state(model).content(at: page.rest) == .drive)
        #expect(model.to == .place(brno))

        let empty = self.model(), others = self.actions(empty)
        others.choose(.place(tabor), .to)
        #expect(page.rest == .low)
        others.goBack()
        #expect(page.rest == .start && empty.search == .resting)
    }

    @Test func theRestGoesToTheModelAndTheWindow() async throws {
        let (model, actions) = try await arrived()
        actions.read(2)
        #expect(model.drive?.read == 2)
        let later = try #require(model.drive).leaving.lowerBound + 3600
        actions.leave(later)
        #expect(model.drive?.trip.leaving == later)
        actions.askForLocation()
        actions.close()
        #expect(page.asked == 1 && page.closed == 1)
    }

    // MARK: The permission

    @Test(arguments: [LocationFailure.denied, .restricted, .switchedOff])
    func allowedInTheSettingsTheRoadIsLookedForAgain(_ failure: LocationFailure) async throws {
        let answers = Answers(failure)
        let model = model { answers.next() }
        model.to = .place(brno)
        try await until { model.search == .noLocation(failure) }
        answers.isAllowed = true
        model.locationIsOpen(isAllowed: true)
        try await until { model.drive != nil }
        #expect(answers.asked == 2)
        model.locationIsOpen(isAllowed: true)
        #expect(model.search == .resting && answers.asked == 2)
    }

    /// "Ask Next Time": only another tap may bring the system's question.
    @Test(arguments: [LocationFailure.denied, .restricted, .switchedOff])
    func undecidedInTheSettingsThePageOffersToTryAgain(_ failure: LocationFailure) async throws {
        let answers = Answers(failure)
        let model = model { answers.next() }
        model.to = .place(brno)
        try await until { model.search == .noLocation(failure) }
        model.locationIsOpen(isAllowed: false)
        #expect(model.search == .noLocation(.notAsked) && answers.asked == 1)
        #expect(RoadProblem(model.search)?.way == .again)
        answers.isAllowed = true
        model.findAgain()
        try await until { model.drive != nil }
        #expect(answers.asked == 2)
    }

    @Test func otherFailuresWaitForAFinger() async throws {
        let answers = Answers(.notFound)
        let model = model { answers.next() }
        model.to = .place(brno)
        try await until { model.search == .noLocation(.notFound) }
        model.locationIsOpen(isAllowed: true)
        #expect(model.search == .noLocation(.notFound) && answers.asked == 1)
    }

    @MainActor private final class Answers {
        var isAllowed = false
        var asked = 0
        let failure: LocationFailure
        init(_ failure: LocationFailure) { self.failure = failure }
        func next() -> Result<Place, LocationFailure> {
            asked += 1
            return isAllowed ? .success(RoadFakes.prague) : .failure(failure)
        }
    }

    private func arrived() async throws -> (RoadModel, RoadActions) {
        let model = model(), actions = actions(model)
        actions.choose(.place(prague), .from)
        actions.choose(.place(brno), .to)
        try await until { model.drive?.stops.allSatisfy { $0.reading != nil } == true }
        return (model, actions)
    }
}

struct MinutesTests {
    @Test(arguments: [0, 17.25, -40_000.5])
    func itGoesOnWithTheClockOfTheApp(_ offset: TimeInterval) {
        let start = Date(timeIntervalSince1970: 1_800_000_010)
        let dates = Array(Minutes(offset: offset).entries(from: start, mode: .normal).prefix(200))
        #expect(dates.first == start)
        #expect(dates[1] > start && dates[1].timeIntervalSince(start) <= 60.01)
        for (date, next) in zip(dates.dropFirst(), dates.dropFirst(2)) {
            #expect(abs(next.timeIntervalSince(date) - 60) < 0.01)
        }
        let seconds = (dates[1].timeIntervalSince1970 + offset).truncatingRemainder(dividingBy: 60)
        #expect(min(seconds, 60 - seconds) < 0.01)
    }
}
