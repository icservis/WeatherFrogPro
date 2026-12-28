import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct PlacesPlanTests {
    private static let warm = PlaceListWeather.Status.known(.init(
        temperature: 21, symbolName: "sun.max", condition: .clear, isDaylight: true))

    private func town(_ id: Int, _ name: String, region: String? = nil) throws -> Place {
        try #require(Place(town: Town(
            id: id, name: name, czechName: nil, region: region, czechRegion: nil, countryCode: "CZ", latitude: 50,
            longitude: Double(id), timeZoneIdentifier: "Europe/Prague", population: 1)))
    }

    private func here() throws -> Place {
        Place(kind: .here(near: nil), coordinate: try #require(Coordinate(latitude: 50, longitude: 14)))
    }

    private func pin(_ name: String?) throws -> Place {
        Place(
            kind: .pin(id: UUID(), name: name, near: nil),
            coordinate: try #require(Coordinate(latitude: 49, longitude: 15)))
    }

    private func book(pinned: [Place], recent: [Place] = [], here: Place? = nil) -> PlaceBook {
        var book = PlaceBook()
        for place in pinned { book.pin(place) }
        for (age, place) in recent.enumerated() { book.use(place, at: .now.addingTimeInterval(Double(-age))) }
        if let here { book.locate(here, at: .now) }
        return book
    }

    private func headings(_ plan: PlacesPlan) -> [PlacesPlan.Heading] {
        plan.items.compactMap { if case .heading(let heading, _) = $0 { heading } else { nil } }
    }

    @Test func thePinnedStandOverTheRecentUnderTheirTitle() throws {
        let (first, second, third) = (try town(1, "A"), try town(2, "B"), try town(3, "C"))
        let plan = PlacesPlan(book: book(pinned: [first, second], recent: [third]), statuses: [:], openID: nil)
        #expect(plan.strips.map(\.name) == ["A", "B", "C"])
        #expect(plan.topHeading == .pinned)
        #expect(headings(plan) == [.recent])
        #expect(plan.canEdit)
    }

    @Test func theCurrentLocationComesFirstAndHasNoActions() throws {
        let plan = PlacesPlan(book: book(pinned: [try town(1, "A")], here: try here()), statuses: [:], openID: nil)
        #expect(plan.strips.first?.isHere == true)
        #expect(plan.strips.first?.actions.isEmpty == true)
        #expect(plan.topHeading == nil)
        #expect(headings(plan) == [.pinned])
    }

    @Test func aSinglePinnedPlaceHasNothingToReorder() throws {
        let one = book(pinned: [try town(1, "A")])
        #expect(!PlacesPlan(book: one, statuses: [:], openID: nil).canEdit)
        // The way out of the edit mode stays.
        #expect(PlacesPlan(book: one, statuses: [:], openID: nil, isEditing: true).canEdit)
    }

    @Test func onlyAnOwnPinCanBeRenamed() throws {
        let (pinned, recent) = (try town(1, "A"), try town(2, "B"))
        let plan = PlacesPlan(
            book: book(pinned: [pinned, try pin("Cottage")], recent: [recent]), statuses: [:], openID: nil)
        #expect(plan.strips.map(\.actions) == [[.unpin, .remove], [.rename, .unpin, .remove], [.pin, .remove]])
    }

    @Test func placesOfOneNameSayWhereTheyAre() throws {
        let plan = PlacesPlan(
            book: book(
                pinned: [try town(1, "Kamenice", region: "Vysočina"), try town(2, "Oslo")],
                recent: [try town(3, "Kamenice", region: "Bohemia")]),
            statuses: [:], openID: nil)
        #expect(plan.strips[0].area?.contains("Vysočina") == true)
        #expect(plan.strips[1].area == nil)
        #expect(plan.strips[2].area?.contains("Bohemia") == true)
    }

    @Test func theSheetOverTheFrogLeavesRoomForHim() throws {
        let places = [try town(1, "A"), try town(2, "B"), try town(3, "C")]
        let list = book(pinned: Array(places.prefix(2)), recent: [places[2]])
        let second = PlacesPlan(book: list, statuses: [:], openID: places[1].id)
        #expect(second.strips.map(\.isUnderFrog) == [true, false, false])
        #expect(!second.isFrogFirst)
        let recent = PlacesPlan(book: list, statuses: [:], openID: places[2].id)
        #expect(recent.items.contains(.heading(.recent, isUnderFrog: true)))
        let first = PlacesPlan(book: list, statuses: [:], openID: places[0].id)
        #expect(first.isFrogFirst)
        #expect(first.top > second.top)
        #expect(first.strips.allSatisfy { !$0.isUnderFrog })
    }

    @Test func theFrogStaysClearOfTheEditButtonOnEveryFirstStrip() throws {
        let places = [try town(1, "A"), try town(2, "B")]
        let pinned = PlacesPlan(book: book(pinned: places), statuses: [:], openID: places[0].id)
        let here = PlacesPlan(book: book(pinned: places, here: try here()), statuses: [:], openID: Place.hereID)
        #expect(here.isFrogFirst && here.canEdit)
        #expect(here.top == pinned.top)
        let alone = PlacesPlan(book: book(pinned: [], here: try self.here()), statuses: [:], openID: Place.hereID)
        #expect(alone.top < here.top)
    }

    @Test func theFrogHoldsTheLowSheetOnlyWithoutAStrip() throws {
        let list = book(pinned: [try town(1, "A")])
        // He would hide a number while "My location" has no position.
        #expect(!PlacesPlan(book: list, statuses: [:], openID: Place.hereID).isFrogBelow)
        #expect(PlacesPlan(book: PlaceBook(), statuses: [:], openID: nil).isFrogBelow)
        #expect(!PlacesPlan(book: list, statuses: [:], openID: list.pinned[0].id).isFrogBelow)
        // Between the removal of the open place and the choice of another one he does not jump down.
        #expect(!PlacesPlan(book: list, statuses: [:], openID: "removed").isFrogBelow)
        let known = book(pinned: [], here: try here())
        #expect(!PlacesPlan(book: known, statuses: [:], openID: Place.hereID).isFrogBelow)
    }

    @Test(arguments: [(150.0, 88.0, 0.0), (700, 88, 409), (225, 240, 0), (580, 240, 0), (1900, 240, 1609)])
    func theListOpensWhereTheOpenPlaceCanBeSeen(top: Double, height: Double, offset: Double) {
        let found = PlacesPlan.firstOffset(of: (top, height), page: 873, foot: 152)
        #expect(Double(found) == offset)
    }

    @Test func aPlaceIsNotLeftUnderAHighLowSheet() {
        let offset = PlacesPlan.firstOffset(of: (900, 240), page: 693, foot: 480)
        #expect(900 - offset < 693 - 480)
    }

    @Test(arguments: [
        PlaceListWeather.Status.onItsWay, .failed(.offline), Self.warm,
    ])
    func theCurrentLocationNamesItsTownWhateverTheWeather(status: PlaceListWeather.Status) throws {
        let near = try #require(Town(
            id: 1, name: "Brno", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ", latitude: 49,
            longitude: 16, timeZoneIdentifier: "Europe/Prague", population: 1))
        let place = Place(
            kind: .here(near: near), coordinate: try #require(Coordinate(latitude: 49, longitude: 16)))
        let plan = PlacesPlan(
            book: book(pinned: [], here: place), statuses: [Place.hereID: status], openID: nil)
        #expect(plan.strips.first?.line.hasPrefix("Brno · ") == true)
    }

    @Test func aListThatIsNotAskedForDoesNotSayThatItLoads() throws {
        let list = book(pinned: [try town(1, "A")])
        #expect(PlacesPlan(book: list, statuses: [:], openID: nil, isAsking: false).strips.first?.line == "")
        #expect(PlacesPlan(book: list, statuses: [:], openID: nil).strips.first?.line.isEmpty == false)
    }

    @Test func thereIsACreditOnlyWithWeather() throws {
        let place = try town(1, "A")
        let list = book(pinned: [place])
        #expect(!PlacesPlan(book: list, statuses: [place.id: .onItsWay], openID: nil).hasWeather)
        #expect(PlacesPlan(book: list, statuses: [place.id: Self.warm], openID: nil).hasWeather)
    }

    @Test(arguments: [
        PlaceListWeather.Status.onItsWay, .failed(.offline), .failed(.notPermitted(detail: "")),
        .failed(.unavailable(detail: "")),
    ])
    func aPlaceWithoutWeatherSaysWhy(status: PlaceListWeather.Status) throws {
        let place = try town(1, "A")
        let strip = try #require(
            PlacesPlan(book: book(pinned: [place]), statuses: [place.id: status], openID: nil).strips.first)
        #expect(strip.row == nil)
        #expect(strip.sky(WeatherFormat()) == nil)
        #expect(!strip.line.isEmpty)
    }
}

struct PlaceOrderTests {
    private let ids: [Place.ID] = ["one", "two", "three"]

    private func order(open: Place.ID? = nil) -> PlaceOrder {
        PlaceOrder(ids: ids, heights: [ids[0]: 80, ids[1]: 80, ids[2]: 120], openID: open)
    }

    @Test(arguments: [(-50.0, 0), (30, 0), (50, 1), (130, 1), (190, 2), (900, 2)])
    func aPlaceComesToRestWhereItsEdgeIsNearest(top: Double, index: Int) {
        var order = order()
        order.move(ids[0], to: top)
        #expect(order.ids.firstIndex(of: ids[0]) == index)
    }

    @Test func theMoveCountsThePlacesBeforeIt() throws {
        var order = order()
        order.move(ids[0], to: 900)
        let down = try #require(order.change(of: ids[0], in: ids))
        #expect(down == (0, 3))
        var up = self.order()
        up.move(ids[2], to: 0)
        let change = try #require(up.change(of: ids[2], in: ids))
        #expect(change == (2, 0))
        #expect(self.order().change(of: ids[1], in: ids) == nil)
    }

    @Test func theFrogHasRoomUnlessHisPlaceIsFirst() {
        #expect(order(open: ids[0]).top(of: ids[2]) == 160)
        #expect(order(open: ids[1]).top(of: ids[1]) == 80 + PlacesPlan.frogRoom)
        #expect(order(open: ids[1]).top(of: ids[2]) == 160 + PlacesPlan.frogRoom)
        #expect(order(open: ids[2]).top(of: ids[1]) == 80)
    }
}

struct TouchPanTests {
    @Test(arguments: [(-20.0, 3.0, true), (20, -10, true), (-10, 10, false), (-3, 20, false), (0, 0, false)])
    func aSlantedFingerScrolls(across: Double, down: Double, isSideways: Bool) {
        #expect(TouchPan.isSideways(CGVector(dx: across, dy: down)) == isSideways)
    }
}

@MainActor
struct PlaceDeskTests {
    private let id: Place.ID = "one"

    @Test func aStripFollowsTheFingerAndStopsAtItsActions() {
        let desk = PlaceDesk()
        desk.push(id, by: -60, usualWidth: 176)
        #expect(desk.pushedID == id)
        #expect(desk.push == 60)
        // Further than its actions it goes only a little.
        desk.push(id, by: -276, usualWidth: 176)
        #expect(desk.push == 201)
        desk.push(id, by: 40, usualWidth: 176)
        #expect(desk.push == 0)
    }

    @Test(arguments: [(-60.0, 0.0, false), (-100, 0, true), (-60, -600, true), (-120, 600, false)])
    func itComesToRestOpenOrClosed(moved: Double, speed: Double, isOpen: Bool) {
        let desk = PlaceDesk()
        desk.push(id, by: moved, usualWidth: 176)
        desk.endPush(speed: speed, animation: nil)
        #expect(desk.push == (isOpen ? 176 : 0))
    }

    @Test func onlyOneIsOpen() {
        let desk = PlaceDesk()
        desk.push(id, by: -170, usualWidth: 176)
        desk.endPush(speed: 0, animation: nil)
        desk.push("two", by: -20, usualWidth: 176)
        #expect(desk.pushedID == "two")
        #expect(desk.push == 20)
    }
}
