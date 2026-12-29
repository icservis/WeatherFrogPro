import Foundation

/// Where roads come from. The app has one on MapKit, which this package does not know.
public protocol RoadSource: Sendable {
    func road(from: Coordinate, to: Coordinate, leaving: Date) async throws(RoadError) -> Road
}

public enum RoadError: Error, Sendable, Hashable {
    /// The service could not be reached.
    case offline
    /// No road leads there.
    case noRoad
    /// The service was asked too often and wants to be left alone for a while.
    case tooMany
    /// The caller went away before an answer arrived.
    case cancelled
    /// Anything else. `detail` is the original error's domain and code, for a developer to read, and never a place.
    case unavailable(detail: String)
}
