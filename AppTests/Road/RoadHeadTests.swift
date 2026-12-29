import Foundation
import Testing
import WeatherFrogKit

struct RoadHeadTests {
    private func length(_ minutes: Double, _ kilometers: Double, _ locale: String = "en_DE") throws -> RoadLength {
        let road = try #require(Road(track: [(50, 14), (49, 14)], length: kilometers * 1000, duration: minutes * 60))
        return RoadLength(road, WeatherFormat(locale: Locale(identifier: locale)))
    }

    @Test(arguments: [
        (295.0, 440.0, "About 4 h 55 min, 440\u{a0}km"), (135, 210.4, "About 2 h 15 min, 210\u{a0}km"),
        (590, 1020, "About 9 h 50 min, 1020\u{a0}km"), (58, 60, "About 1 h, 60\u{a0}km"),
        (34, 21, "About 35 min, 21\u{a0}km"), (1, 0.6, "About 5 min, 0,6\u{a0}km"),
    ])
    func timeAndLength(_ minutes: Double, _ kilometers: Double, _ text: String) throws {
        #expect(try length(minutes, kilometers).text == text)
    }

    @Test func milesWhereRoadsAreMeasuredInThem() throws {
        #expect(try length(295, 440, "en_US").distance == "273\u{a0}mi")
        #expect(try length(295, 440, "en_GB").distance == "273\u{a0}mi")
        #expect(try length(295, 440, "cs_CZ").distance == "440\u{a0}km")
    }

    @Test func aVoiceSaysTheUnitsOfTime() throws {
        #expect(try length(295, 440, "en_DE").spoken == "About 4 hours, 55 minutes, 440\u{a0}km")
    }

    @Test func bothEndsAreKnownOnceEachHasAPlace() throws {
        let here = try #require(RoadSamples.here), other = try #require(RoadSamples.places.last)
        var state = RoadPageState(now: RoadSamples.now)
        #expect(state.ends.isEmpty)
        state.to = .place(other)
        // "My location" is chosen but not found yet.
        #expect(state.ends.isEmpty)
        state.here = here
        #expect(state.ends.map(\.coordinate) == [here.coordinate, other.coordinate])
        #expect(state.ends.map(\.end) == [.here, .place(other)])
        state.from = nil
        #expect(state.ends.isEmpty)
    }

    @Test func whereTheCrossLeads() {
        var state = RoadPageState(now: RoadSamples.now)
        #expect(state.wayOut(at: .start) == .close && state.wayOut(at: .typing) == .close)
        state.search = .finding
        #expect(state.wayOut(at: .low) == .ends)
        state.drive = RoadSamples.drive()
        #expect(state.wayOut(at: .low) == .drive && state.wayOut(at: .start) == .drive)
        state.search = .resting
        #expect(state.wayOut(at: .low) == .close && state.wayOut(at: .up) == .close)
    }

    @Test func theCrossFirstEndsWhatLiesOverThePage() {
        var state = RoadPageState(now: RoadSamples.now)
        #expect(state.wayOut(at: .typing, isCovered: true) == .cover)
        state.drive = RoadSamples.drive()
        #expect(state.wayOut(at: .low, isCovered: true) == .cover)
    }

    @Test(arguments: [
        (RoadWayOut.cover, ["uncover"]), (.close, ["close"]), (.drive, ["back", "low"]), (.ends, ["back", "start"]),
    ])
    @MainActor func whatTheCrossAndEscapeDo(_ way: RoadWayOut, _ steps: [String]) {
        var done: [String] = []
        var actions = RoadActions()
        actions.close = { done.append("close") }
        actions.goBack = { done.append("back") }
        actions.show = { done.append("\($0)") }
        actions.leave(way) { done.append("uncover") }
        #expect(done == steps)
    }
}
