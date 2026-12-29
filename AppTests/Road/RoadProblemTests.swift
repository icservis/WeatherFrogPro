import Foundation
import Testing
import WeatherFrogKit

struct RoadProblemTests {
    @Test(arguments: [RoadSearch.resting, .locating, .finding])
    func nothingHasFailedYet(_ search: RoadSearch) {
        #expect(RoadProblem(search) == nil)
    }

    @Test(arguments: [LocationFailure.denied, .restricted, .switchedOff])
    func whatOnlyTheSettingsCanChangeLeadsThere(_ failure: LocationFailure) throws {
        let problem = try #require(RoadProblem(.noLocation(failure)))
        let way = LocationWay(isLocating: false, problem: failure, hasHere: false)
        #expect(problem.way == .settings(way) && problem.sentence == way.sentence && problem.needsTown)
    }

    @Test(arguments: [LocationFailure.notFound, .notAsked, .cancelled])
    func aPositionThatWasNotFoundCanBeLookedForAgain(_ failure: LocationFailure) throws {
        let problem = try #require(RoadProblem(.noLocation(failure)))
        #expect(problem.way == .again && problem.needsTown)
    }

    @Test func everyFailureOfTheRoadSaysWhatItIs() throws {
        let errors: [RoadError] = [.noRoad, .offline, .tooMany, .unavailable(detail: "x")]
        let problems = try errors.map { try #require(RoadProblem(.failed($0))) }
        #expect(Set(problems.map { String(localized: $0.sentence) }).count == errors.count)
        #expect(problems.allSatisfy { $0.way == .again && !$0.needsTown })
    }
}

struct RoadWarningListTests {
    @Test func theWorstComesFirstWithThePlacesItIsGivenFor() throws {
        let drive = try #require(RoadSamples.drive(.normal, .warned))
        let list = try #require(RoadWarningList(drive))
        #expect(list.warnings.map(\.severity) == [.severe, .minor])
        let names = drive.stops.map { drive.name(of: $0.stop) }
        #expect(list.places[list.warnings[0]] == [names[1], names[2]].formatted(.list(type: .and)))
        #expect(list.places[list.warnings[1]] == names[2])
    }

    @Test func aDriveWithoutAnyHasNoList() throws {
        #expect(RoadWarningList(try #require(RoadSamples.drive())) == nil)
    }
}
