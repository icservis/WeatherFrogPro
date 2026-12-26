import Foundation
import Testing
import WeatherFrogKit

struct LocationWayTests {
    @Test func theCurrentLocationInTheListNeedsNoButton() {
        let way = LocationWay(isLocating: true, problem: .denied, hasHere: true)
        #expect(way.button == nil)
        #expect(way.sentence == nil)
    }

    @Test func whileItLooksNothingElseIsOffered() {
        let way = LocationWay(isLocating: true, problem: .notFound, hasHere: false)
        #expect(way.button == .looking)
        #expect(way.sentence == nil)
    }

    @Test(arguments: [
        (nil, LocationWay.Button.use, false), (.notAsked, .use, false), (.cancelled, .use, false),
        (.notFound, .use, true), (.denied, .settings, true), (.restricted, .settings, true),
        (.switchedOff, .settings, true),
    ] as [(LocationFailure?, LocationWay.Button, Bool)])
    func aProblemSaysWhatItIsAndOffersTheWayOut(
        problem: LocationFailure?, button: LocationWay.Button, hasSentence: Bool
    ) {
        let way = LocationWay(isLocating: false, problem: problem, hasHere: false)
        #expect(way.button == button)
        #expect((way.sentence != nil) == hasSentence)
    }
}

struct TownAnswerTests {
    private func town(_ id: Int, latitude: Double = 50) -> Town {
        Town(
            id: id, name: "T\(id)", czechName: nil, region: nil, czechRegion: nil, countryCode: "CZ",
            latitude: latitude, longitude: 14, timeZoneIdentifier: "Europe/Prague", population: 1)
    }

    @Test func thereIsNoAnswerBeforeTheTownsAreRead() {
        #expect(TownAnswer(.nothing) == nil)
        #expect(TownAnswer(.failed) == .unread)
        #expect(TownAnswer(.found([])) == .nothing)
    }

    @Test func theBestStaysFirstAndWhatIsNotOnEarthGoes() throws {
        let answer = TownAnswer(.found([town(1), town(2, latitude: 200), town(3)]))
        guard case .found(let hits) = answer else {
            Issue.record("Expected towns, got \(String(describing: answer))")
            return
        }
        #expect(hits.map(\.name) == ["T1", "T3"])
    }
}

struct FootRoomTests {
    @Test func theWordsLeaveTheFrogAndTheButtonsInSight() {
        let room = FootRoom(page: 874, own: 464, edge: 188, limit: 70)
        #expect(room.height == 222)
    }

    @Test func whereThatWouldLeaveTooLittleTheSheetGoesUpToTheClock() {
        let room = FootRoom(page: 693, own: 480, edge: 250, limit: 70)
        #expect(room.height == 143)
    }

    @Test(arguments: [568.0, 667, 693, 874], [400.0, 480, 520])
    func theSheetNeverGoesOverItsLimitWhileThereIsRoomForALine(page: Double, own: Double) {
        let room = FootRoom(page: page, own: own, edge: 225, limit: 30)
        #expect(room.height >= 44)
        if page - own - 30 >= 44 { #expect(page - own - room.height >= 30) }
    }

    /// The best town stands at the end, next to the field.
    @Test(arguments: [(600.0, 56.0, 224.0, 376.0), (600, 290, 140, 310), (100, 56, 224, 0), (290, .infinity, 110, 0)])
    func whatIsReadFirstIsInSight(words: Double, last: Double, room: Double, offset: Double) {
        #expect(Double(FootRoom.offset(of: words, last: last, in: room)) == offset)
    }
}
