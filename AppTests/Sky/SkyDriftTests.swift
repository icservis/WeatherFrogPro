import CoreGraphics
import Testing

@Suite struct SkyDriftTests {
    private func drift(
        _ frame: CGRect = CGRect(x: 30, y: 40, width: 200, height: 100), repeats: SkyDrift.Repeats = .both,
        period: CGSize? = nil, speed: CGVector = CGVector(dx: 7, dy: 11)
    ) -> SkyDrift {
        SkyDrift(
            id: "one", picture: SkyPicture(name: "none") { nil }, frame: frame, repeats: repeats, period: period,
            speed: speed)
    }

    /// Whatever way it goes, no moment leaves a gap at any side, on a phone as on a wide window.
    @Test(arguments: [(7.0, 11.0), (-7, 11), (7, -11), (-7, -11), (0, 0), (300, 900)], [402.0, 2000])
    func nowhereAGap(speed: (dx: Double, dy: Double), width: Double) {
        let drift = drift(speed: CGVector(dx: speed.dx, dy: speed.dy))
        let size = CGSize(width: width, height: 534)
        let corners = drift.corners(in: size)
        for moment in stride(from: 0.0, through: 120, by: 0.7) {
            let way = drift.way(at: moment)
            for (x, y) in [(0.0, 0.0), (width - 0.1, 0), (0, 533.9), (width - 0.1, 533.9), (width / 2, 267)] {
                let covering = corners.filter {
                    CGRect(origin: $0, size: drift.frame.size).offsetBy(dx: way.dx, dy: way.dy)
                        .contains(CGPoint(x: x, y: y))
                }
                #expect(covering.count == 1)
            }
        }
    }

    @Test func noMoreLayersThanItTakes() {
        let size = CGSize(width: 402, height: 534)
        #expect(drift(CGRect(x: 0, y: 0, width: 640, height: 640), repeats: .across).corners(in: size).count == 2)
        #expect(drift(CGRect(x: 0, y: 0, width: 260, height: 380)).corners(in: size).count <= 9)
    }

    @Test func aCloudAloneStaysWhereItIsPut() {
        let drift = drift(repeats: [])
        #expect(drift.corners(in: CGSize(width: 402, height: 534)) == [CGPoint(x: 30, y: 40)])
        #expect(drift.way(at: 50) == .zero)
        #expect(drift.turns.across == nil)
    }

    /// It comes in from beyond the side and not in the middle of the sky.
    @Test func aCloudWithRoomAroundItComesBack() {
        let drift = drift(repeats: .across, period: CGSize(width: 900, height: 0), speed: CGVector(dx: 10, dy: 0))
        let size = CGSize(width: 402, height: 534)
        #expect(drift.turns.across == 90)
        let corners = drift.corners(in: size)
        #expect(corners.contains { $0.x == 30 })
        for corner in corners where corner.x != 30 {
            #expect(corner.x + 200 <= 0 || corner.x >= 402)
        }
    }

    @Test func theLightComesBackToWhereItBegan() {
        let pulse = SkyPulse(
            beats: [.init(time: 2, light: 0), .init(time: 2.1, light: 1), .init(time: 3, light: 0)], period: 10,
            still: 0)
        let course = pulse.course
        #expect(course.first?.time == 0)
        #expect(course.last?.time == 10)
        #expect(course.first?.light == course.last?.light)
        #expect(course.map(\.time) == course.map(\.time).sorted())
    }
}
