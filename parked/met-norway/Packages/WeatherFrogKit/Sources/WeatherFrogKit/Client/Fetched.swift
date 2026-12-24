import Foundation

/// An answer and how old it is.
public struct Fetched<Value: Sendable>: Sendable {
    public let value: Value
    /// Old data: the request failed, or the proxy could not reach MET.
    public let isStale: Bool
    /// When the answer was last received or confirmed.
    public let fetchedAt: Date
    public let expires: Date
}
