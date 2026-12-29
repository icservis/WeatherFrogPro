import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct RoadSamplesTests {
    private let english = WeatherFormat(locale: Locale(identifier: "en_GB"))

    @Test(arguments: [
        (RoadSamples.Length.short, ["08:00", "09:20", "10:15"], "Snow, 08:40 to 09:50."),
        (.normal, ["08:00", "08:55", "09:35", "10:40", "12:00", "12:55"], "Fog, snow and rain, 08:30 to 11:20."),
        (.long, ["08:00", "08:50", "09:25", "10:20", "11:20", "12:20", "13:00", "14:00", "14:25", "15:25", "16:25",
            "17:05", "17:50"], "Fog, snow and rain, 08:25 to 12:40."),
    ])
    func theTimesOfTheDrawing(_ length: RoadSamples.Length, _ times: [String], _ sentence: String) throws {
        let drive = try #require(RoadSamples.drive(length))
        #expect(drive.stops.map { drive.trip.time(at: $0.stop, english) } == times)
        #expect(drive.summary?.text(english) == sentence)
        #expect(drive.stops.allSatisfy { $0.reading != nil })
    }

    @Test func theLongOneEndsInTheNight() throws {
        let drive = try #require(RoadSamples.drive(.long))
        #expect(drive.stops.filter { $0.reading?.hour.isDaylight == false }.map(\.id) == [10, 11, 12])
    }

    @Test func theOtherStates() throws {
        func drive(_ weather: RoadSamples.Weather) throws -> RoadDrive {
            try #require(RoadSamples.drive(.normal, weather))
        }
        let coming = try drive(.coming)
        #expect(coming.stops.allSatisfy { $0.weather == .onItsWay } && coming.summary == nil)
        let partly = try drive(.partly)
        #expect(partly.stops.filter { $0.reading == nil }.map(\.id) == [4] && partly.summary != nil)
        #expect(try drive(.tooFar).stops.last?.weather == .tooFar)
        #expect(try drive(.failed).stops.allSatisfy { $0.weather == .failed(.offline) })
        #expect(try drive(.warned).warnings.map(\.stops) == [[1, 2], [2]])
        #expect(try drive(.known).warnings.isEmpty)
    }

    @Test func theRoadFillsItsFrameWithTheNorthAbove() throws {
        let road = try #require(RoadSamples.drive(.normal)).trip.road
        let frame = CGRect(x: 70, y: 140, width: 262, height: 300), fit = RoadFit(road, in: frame)
        let points = road.points.map(fit.point)
        let box = points.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        #expect(frame.insetBy(dx: -0.01, dy: -0.01).contains(box))
        #expect(abs(box.height - 300) < 0.01 || abs(box.width - 262) < 0.01)
        #expect(points[0].y < points[points.count - 1].y)
    }

    @Test func whatLiesOnTheSheet() throws {
        var state = RoadPageState(now: RoadSamples.now)
        #expect(state.content(at: .start) == .ends && state.content(at: .typing) == .ends)
        // Without a drive, and none looked for, there is nothing to wait for.
        #expect(state.content(at: .low) == .ends && state.stand(at: .up) == .start)
        #expect(state.stand(at: .typing) == .typing)
        state.drive = RoadSamples.drive()
        #expect(state.content(at: .low) == .drive && state.content(at: .up) == .drive)
        #expect(state.stand(at: .up) == .up)
        // The drive that is there is not shown while another road is looked for.
        state.search = .finding
        #expect(state.content(at: .low) == .search)
    }

    @Test func theWeatherIsToldOnceEachStopHasItsAnswer() {
        var state = RoadPageState(now: RoadSamples.now)
        #expect(state.answeredRoad == nil)
        state.drive = RoadSamples.drive(.normal, .coming)
        #expect(state.answeredRoad == nil)
        for weather in [RoadSamples.Weather.known, .partly, .failed] {
            state.drive = RoadSamples.drive(.normal, weather)
            #expect(state.answeredRoad == state.drive?.trip.road && state.answeredRoad != nil)
        }
        state.search = .finding
        #expect(state.answeredRoad == nil)
    }

    @Test func whereAVoiceGoesWhenAFieldHasClosed() {
        let places = RoadSamples.places.map(RoadEnd.place)
        // The other end is still missing.
        #expect(RoadPageState.row(after: .to, was: nil, from: nil, to: places[0]) == .from)
        #expect(RoadPageState.row(after: .from, was: .here, from: places[0], to: nil) == .to)
        // Nothing was chosen.
        #expect(RoadPageState.row(after: .from, was: .here, from: .here, to: nil) == .from)
        #expect(RoadPageState.row(after: .to, was: nil, from: .here, to: nil) == .to)
        #expect(RoadPageState.row(after: .to, was: places[0], from: .here, to: places[1]) == .to)
    }
}
