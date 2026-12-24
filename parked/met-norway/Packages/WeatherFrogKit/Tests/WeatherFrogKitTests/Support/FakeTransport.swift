import Foundation
@testable import WeatherFrogKit

/// Records requests and answers from a queue. No network.
actor FakeTransport: HTTPTransport {
    private(set) var requests: [URLRequest] = []
    private var answers: [Result<TransportResponse, URLError>] = []
    private var isHeld = false
    private var held: [CheckedContinuation<Void, Never>] = []

    func enqueue(_ response: TransportResponse) {
        answers.append(.success(response))
    }

    func enqueueFailure(_ code: URLError.Code = .notConnectedToInternet) {
        answers.append(.failure(URLError(code)))
    }

    /// Makes requests wait until `release()`.
    func hold() {
        isHeld = true
    }

    func release() {
        isHeld = false
        held.forEach { $0.resume() }
        held = []
    }

    func send(_ request: URLRequest) async throws -> TransportResponse {
        requests.append(request)
        if isHeld {
            await withCheckedContinuation { held.append($0) }
        }
        // As URLSession does when its task is cancelled.
        if Task.isCancelled { throw URLError(.cancelled) }
        guard !answers.isEmpty else { throw URLError(.unknown) }
        return try answers.removeFirst().get()
    }
}
