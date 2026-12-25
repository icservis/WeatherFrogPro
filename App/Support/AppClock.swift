import Foundation

/// The time the views show. It is the real one, except in a sample build started with
/// `-sampleNow 2026-12-25T07:30:00Z`, or with `-sampleMood` or `-samplePlaces moods`, which then
/// runs on from that moment.
enum AppClock {
    static let offset: TimeInterval = {
        #if SAMPLE_WEATHER
        let asked = UserDefaults.standard.string(forKey: "sampleNow").flatMap { try? Date($0, strategy: .iso8601) }
        if let date = asked ?? SamplePlaces.startMoment {
            return date.timeIntervalSinceNow
        }
        #endif
        return 0
    }()

    static var now: Date { Date() + offset }
}
