import Foundation

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    /// The default session has no URL cache: `ForecastStore` does the caching,
    /// and a cache underneath would hide 304 answers.
    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.urlCache = nil
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: configuration)
        }
    }

    public func send(_ request: URLRequest) async throws -> TransportResponse {
        let (body, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields {
            if let name = name as? String, let value = value as? String {
                headers[name] = value
            }
        }
        return TransportResponse(status: http.statusCode, headers: headers, body: body)
    }
}
