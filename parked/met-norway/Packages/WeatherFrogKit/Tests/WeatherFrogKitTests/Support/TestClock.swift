import Foundation
import Synchronization

final class TestClock: Sendable {
    private let current: Mutex<Date>

    /// Defaults to the moment the fixtures were recorded.
    init(_ start: String = "2026-12-24T14:33:07Z") {
        current = Mutex(try! Date(start, strategy: .iso8601))
    }

    var now: Date { current.withLock { $0 } }

    func advance(by seconds: TimeInterval) {
        current.withLock { $0 += seconds }
    }
}
