import Foundation

public struct TransportResponse: Sendable {
    public let status: Int
    public let body: Data
    private let headers: [String: String]

    public init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.status = status
        self.body = body
        self.headers = Dictionary(
            headers.map { ($0.key.lowercased(), $0.value) }, uniquingKeysWith: { first, _ in first })
    }

    /// Header names are case-insensitive.
    public func header(_ name: String) -> String? {
        headers[name.lowercased()]
    }
}
