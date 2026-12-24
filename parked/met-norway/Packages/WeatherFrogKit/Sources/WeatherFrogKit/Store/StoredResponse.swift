import Foundation

/// A raw response body and what is needed to judge and revalidate it.
struct StoredResponse: Sendable, Equatable {
    var body: Data
    var savedAt: Date
    var expires: Date
    /// The `Last-Modified` header exactly as received, to be echoed back.
    var lastModified: String?
    /// The proxy said this is an old answer.
    var isStale: Bool
}
