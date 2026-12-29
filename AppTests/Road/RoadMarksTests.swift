import CoreGraphics
import Testing
import WeatherFrogKit

struct RoadMarksTests {
    private let stage = RoadStage(size: CGSize(width: 402, height: 874), safeTop: 62, safeBottom: 34)

    private func marks(_ rest: RoadStage.Rest = .low, read: RoadStop.ID? = nil) throws -> (RoadDrive, RoadMarks) {
        let drive = try #require(RoadSamples.drive(.normal, read: read)), isSmall = stage.hasSmallSigns(rest)
        let fit = RoadCamera.fit(road: drive.trip.road, here: nil, rest: rest, in: stage)
        let sign = isSmall ? CGSize(width: 58, height: 28) : CGSize(width: 104, height: 34)
        let question = RoadMarks.Question(
            drive: drive, fit: fit, signs: Dictionary(uniqueKeysWithValues: drive.stops.map { ($0.id, sign) }),
            stage: stage, rest: rest, isMirrored: false)
        return (drive, RoadMarks(question, trace: RoadTrace(drive.trip.road, level: RoadTrace.level(fit))))
    }

    @Test(arguments: [RoadStage.Rest.low, .up])
    func aTapOnASignOrADotMeansItsStop(_ rest: RoadStage.Rest) throws {
        let (drive, marks) = try marks(rest)
        #expect(marks.signs.count == 6)
        for stop in drive.stops {
            let spot = try #require(marks.spots[stop.id]), sign = try #require(marks.signs[stop.id])
            #expect(marks.stop(at: spot) == stop.id)
            #expect(marks.stop(at: CGPoint(x: sign.midX, y: sign.midY)) == stop.id)
            #expect(marks.stop(at: CGPoint(x: sign.minX + 1, y: sign.midY)) == stop.id)
        }
        #expect(marks.stop(at: CGPoint(x: 30, y: 200)) == nil)
    }

    @Test func aFingerHasFortyFourPoints() throws {
        let (drive, marks) = try marks()
        // The last stop has no other near it.
        let last = try #require(drive.stops.last?.id), spot = try #require(marks.spots[last])
        let sign = try #require(marks.signs[last])
        #expect(marks.stop(at: CGPoint(x: spot.x, y: spot.y + 21)) == last)
        #expect(marks.stop(at: CGPoint(x: spot.x, y: spot.y + 23)) == nil)
        #expect(marks.stop(at: CGPoint(x: sign.midX, y: sign.midY + 21)) == last)
        #expect(marks.stop(at: CGPoint(x: sign.midX, y: sign.midY + 23)) == nil)
    }

    @Test func aSignIsHeldAtItsStop() throws {
        let (drive, marks) = try marks()
        for stop in drive.stops {
            let frame = try #require(marks.frame(of: stop.id)), spot = try #require(marks.spots[stop.id])
            let sign = try #require(marks.signs[stop.id])
            #expect(frame.contains(sign) && frame.insetBy(dx: -0.01, dy: -0.01).contains(spot))
        }
    }

    @Test func beforeTheSignsAreMeasuredThereAreOnlyDots() throws {
        let drive = try #require(RoadSamples.drive())
        let fit = RoadCamera.fit(road: drive.trip.road, here: nil, rest: .low, in: stage)
        let marks = RoadMarks(
            RoadMarks.Question(drive: drive, fit: fit, signs: [:], stage: stage, rest: .low, isMirrored: false),
            trace: RoadTrace(drive.trip.road, level: 0))
        #expect(marks.spots.count == 6 && marks.signs.isEmpty && marks.frame(of: 0) == nil)
    }
}
