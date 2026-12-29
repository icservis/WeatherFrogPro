import CoreGraphics
import Foundation
import Testing

struct RoadKnobTests {
    private let knob = RoadKnob(width: 362, isMirrored: false)
    private let mirrored = RoadKnob(width: 362, isMirrored: true)

    @Test func itDoesNotPassTheEndsOfTheTrack() {
        #expect(knob.x(0) == 14 && knob.x(1) == 348 && knob.x(0.5) == 181)
        #expect(mirrored.x(0) == 348 && mirrored.x(1) == 14)
        #expect(knob.share(at: -50) == 0 && knob.share(at: 900) == 1)
        #expect(mirrored.share(at: -50) == 1 && mirrored.share(at: 900) == 0)
    }

    @Test(arguments: [0, 0.1875, 0.5, 1])
    func aPlaceMeansItsShare(_ share: Double) {
        #expect(abs(knob.share(at: knob.x(share)) - share) < 0.0001)
        #expect(abs(mirrored.share(at: mirrored.x(share)) - share) < 0.0001)
    }

    @Test func aFingerOnTheKnobHasItWhereItTookIt() {
        #expect(knob.grip(at: 191, knob: 0.5) == 10 && knob.grip(at: 160, knob: 0.5) == -21)
        // Elsewhere the knob comes to the finger.
        #expect(knob.grip(at: 210, knob: 0.5) == 0)
    }

    @Test(arguments: [("en_GB", 5, "5"), ("cs_CZ", 5, "5"), ("en_GB", 22, "24"), ("en_US", 5, "5 AM")])
    func theHoursAreNamedAsTheClockCounts(_ locale: String, _ hour: Int, _ name: String) throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let text = hour == 22 ? "2026-12-30T22:00:00+01:00" : "2026-12-30T08:00:00+01:00"
        let hours = RoadHours(showing: try Date(text, strategy: .iso8601), in: zone)
        let mark = try #require(hour == 22 ? hours.marks.last : hours.marks.first)
        let written = hours.name(of: mark, locale: Locale(identifier: locale))
        // The system puts a narrow space before "AM".
        #expect(written.replacing("\u{202F}", with: " ") == name)
    }
}
