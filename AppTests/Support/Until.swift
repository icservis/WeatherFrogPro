import Foundation
import Testing

/// Waits for something that happens soon.
///
/// Beside the tests that draw whole skies the main actor may be away for minutes, so time alone does not end it: the
/// model has had its turns as well.
@MainActor
func until(_ isTrue: () async -> Bool, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let end = ContinuousClock.now + .seconds(10)
    var looks = 0
    while await !isTrue() {
        try #require(ContinuousClock.now < end || looks < 500, "It never happened", sourceLocation: sourceLocation)
        looks += 1
        try await Task.sleep(for: .milliseconds(10))
    }
}
