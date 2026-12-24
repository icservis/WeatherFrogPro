import Foundation

/// The time the views show. It is the real one, except in a sample build started with
/// `-sampleNow 2026-12-25T07:30:00Z`, which then runs on from that moment.
enum AppClock {
    static let offset: TimeInterval = {
        #if SAMPLE_WEATHER
        if let text = UserDefaults.standard.string(forKey: "sampleNow"),
           let date = try? Date(text, strategy: .iso8601) {
            return date.timeIntervalSinceNow
        }
        #endif
        return 0
    }()

    static var now: Date { Date() + offset }
}
