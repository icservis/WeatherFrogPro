import Foundation

/// Why there is no answer at all. With an older answer stored, the client returns that instead.
public enum ForecastError: Error, Sendable, Equatable {
    /// No HTTP answer arrived.
    case offline
    /// Too many requests (429, or 503 with `Retry-After`).
    case throttled(retryAt: Date?)
    /// The proxy refused the request.
    case rejected(status: Int, message: String?)
    /// The proxy or MET behind it failed (5xx).
    case serverFailure(status: Int)
    /// The answer could not be understood.
    case unreadableAnswer
}
