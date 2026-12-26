import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

/// What the phone's plan of the places says for the column of a wide window.
struct WidePlacesPlanTests {
    private func town(_ id: Int) throws -> Place {
        try #require(Place(town: Town(
            id: id, name: "\(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1)))
    }

    private func here() throws -> Place {
        Place(kind: .here(near: nil), coordinate: try #require(Coordinate(latitude: 50, longitude: 14)))
    }

    private func plan(here: Place? = nil, pinned: [Place] = [], recent: [Place] = []) -> PlacesPlan {
        var book = PlaceBook()
        for place in pinned { book.pin(place) }
        for (age, place) in recent.enumerated() { book.use(place, at: .now.addingTimeInterval(Double(-age))) }
        if let here { book.locate(here, at: .now) }
        return PlacesPlan(book: book, statuses: [:], openID: nil, isColumn: true)
    }

    private func bands(_ plan: PlacesPlan) -> [PlacesPlan.Heading] {
        plan.items.compactMap { if case .heading(let heading, _) = $0 { heading } else { nil } }
    }

    /// The title of the first group stands on the sky, the others on bands of paper.
    @Test func theFirstGroupAlwaysHasItsTitleOverTheList() throws {
        let all = plan(here: try here(), pinned: [try town(1)], recent: [try town(2)])
        #expect(all.topHeading == .here)
        #expect(bands(all) == [.pinned, .recent])

        let pinned = plan(pinned: [try town(1)], recent: [try town(2)])
        #expect(pinned.topHeading == .pinned)
        #expect(bands(pinned) == [.recent])

        let recent = plan(recent: [try town(2)])
        #expect(recent.topHeading == .recent)
        #expect(bands(recent).isEmpty)

        let hereAndRecent = plan(here: try here(), recent: [try town(2)])
        #expect(hereAndRecent.topHeading == .here)
        #expect(bands(hereAndRecent) == [.recent])
    }

    @Test func withoutPlacesThereIsNoTitle() {
        #expect(plan().topHeading == nil)
        #expect(plan().items.isEmpty)
    }

    /// No frog sits on the open strip, so it needs no room over it.
    @Test func aStripIsNoFurtherDownUnderTheOpenOne() {
        let heights: [Place.ID: CGFloat] = ["a": 64, "b": 64, "c": 64]
        let ids = ["a", "b", "c"]
        let phone = PlaceOrder(ids: ids, heights: heights, openID: ids[1])
        let column = PlaceOrder(ids: ids, heights: heights, openID: ids[1], frogRoom: 0)
        #expect(column.top(of: ids[2]) == 128)
        #expect(phone.top(of: ids[2]) == 128 + PlacesPlan.frogRoom)
    }

    @MainActor
    @Test func aStripThatIsDraggedHasItsNewPlaceInTheListAtOnce() throws {
        var book = PlaceBook()
        let towns = try [town(1), town(2), town(3)]
        for place in towns { book.pin(place) }
        let desk = PlaceDesk()
        #expect(desk.arranged(book).pinned.map(\.id) == towns.map(\.id))
        for (index, place) in towns.enumerated() {
            desk.frames[place.id] = CGRect(x: 0, y: CGFloat(index) * 64, width: 288, height: 64 + PlacesPlan.lap)
        }
        let plan = PlacesPlan(book: book, statuses: [:], openID: towns[1].id, isColumn: true)
        desk.drag(towns[0].id, by: 130, in: plan, frogRoom: 0, animation: nil)
        #expect(desk.arranged(book).pinned.map(\.id) == [towns[1].id, towns[2].id, towns[0].id])
        // The book itself waits until the place is let go.
        #expect(book.pinned.map(\.id) == towns.map(\.id))
    }
}

struct ColumnSearchTests {
    @Test func whyThereAreNoTownsIsSaidInWords() {
        #expect(TownAnswer.nothing.sentence != nil)
        #expect(TownAnswer.unread.sentence != nil)
        #expect(TownAnswer.found([]).sentence == nil)
    }
}

/// The page beside a search with a keyboard on the screen.
struct WideKeyboardTests {
    private func stage(keyboard: CGFloat) -> WideStage {
        WideStage(
            size: CGSize(width: 1194, height: 834), hasPlacesOpen: true, isMac: false, bar: 0, safeTop: 24,
            hasLargeText: false, fold: nil, isPushed: false, keyboard: keyboard)
    }

    @Test func onlyTheRowWithTheMarkComesUp() {
        let (rest, typing) = (stage(keyboard: 0), stage(keyboard: 400))
        #expect(typing.markTop == rest.markTop - 400)
        #expect(typing.rim == rest.rim)
        #expect(typing.inside == rest.inside)
        #expect(rest.clear == rest.inside)
        #expect(typing.clear == max(0, rest.inside - 400))
    }

    @Test func aKeyboardThatCoversTheSheetLeavesNothingOfIt() {
        #expect(stage(keyboard: 700).clear == 0)
    }
}
