import Foundation

public protocol HTTPTransport: Sendable {
    /// Throws only when no HTTP answer arrived.
    func send(_ request: URLRequest) async throws -> TransportResponse
}
