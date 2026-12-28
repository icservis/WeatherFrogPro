import Foundation
import Testing
import WeatherKit
@testable import WeatherFrogKit

@Suite struct ErrorTests {
    @Test(arguments: [
        URLError.Code.notConnectedToInternet, .cannotFindHost, .dnsLookupFailed, .timedOut, .networkConnectionLost,
    ])
    func noConnectionIsOffline(code: URLError.Code) {
        #expect(ForecastError.classify(URLError(code)) == .offline)
    }

    @Test func cancellationIsNotAFailure() {
        #expect(ForecastError.classify(CancellationError()) == .cancelled)
        #expect(ForecastError.classify(URLError(.cancelled)) == .cancelled)
    }

    @Test func refusalIsNotPermitted() {
        guard case .notPermitted = ForecastError.classify(WeatherError.permissionDenied) else {
            Issue.record("permissionDenied was not recognised")
            return
        }
        #expect(ForecastError.classify(tokenError(answer: "HTTP 401"))
            == .notPermitted(detail: "WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors 2"))
    }

    /// Seen on 2026-12-24 with a failing connection: the same domain and code as a refusal, but no reason.
    @Test func signInWithoutAnAnswerIsOffline() {
        #expect(ForecastError.classify(tokenError(answer: nil)) == .offline)
    }

    private func tokenError(answer: String?) -> NSError {
        NSError(
            domain: "WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors", code: 2,
            userInfo: answer.map { [NSLocalizedFailureReasonErrorKey: $0] } ?? [:])
    }

    @Test func theReasonIsFoundWhenWrapped() {
        let token = NSError(
            domain: "WDSJWTAuthenticator", code: 7, userInfo: [NSLocalizedFailureReasonErrorKey: "HTTP 401"])
        let wrapped = NSError(domain: "Outer", code: 1, userInfo: [NSUnderlyingErrorKey: token])
        #expect(ForecastError.classify(wrapped) == .notPermitted(detail: "Outer 1, underlying WDSJWTAuthenticator 7"))

        let twice = NSError(
            domain: "Top", code: 3,
            userInfo: [NSUnderlyingErrorKey: NSError(
                domain: "Middle", code: 2, userInfo: [NSUnderlyingErrorKey: URLError(.timedOut)])])
        #expect(ForecastError.classify(twice) == .offline)
    }

    /// WeatherKit's own errors hold their cause as an associated value, without declaring it as underlying.
    @Test func theReasonIsFoundInsideASwiftError() {
        enum ClientError: Error { case network(any Error), labelled(cause: any Error), other(String) }
        struct RetriedError: Error { let errors: [any Error] }

        #expect(ForecastError.classify(ClientError.network(URLError(.cannotFindHost))) == .offline)
        #expect(ForecastError.classify(ClientError.labelled(cause: URLError(.timedOut))) == .offline)
        #expect(ForecastError.classify(RetriedError(errors: [ClientError.network(URLError(.timedOut))])) == .offline)
        guard case .unavailable = ForecastError.classify(ClientError.other("text")) else {
            Issue.record("an error without a cause was misread")
            return
        }
    }

    @Test func anythingElseIsUnavailableWithDomainAndCode() {
        #expect(ForecastError.classify(NSError(domain: "Some", code: 42)) == .unavailable(detail: "Some 42"))
        #expect(ForecastError.classify(URLError(.badServerResponse))
            == .unavailable(detail: "NSURLErrorDomain -1011"))
    }

    /// A service may put the place it was asked for into its message or its address.
    @Test func theCodeForTheLogHasNoPlace() throws {
        let place = "Prague 50.09, 14.42"
        let told: [String: Any] = [
            NSLocalizedDescriptionKey: place, NSLocalizedFailureReasonErrorKey: place,
            NSURLErrorFailingURLErrorKey: try #require(URL(string: "https://example.com/50.09/14.42")),
        ]
        let cause = NSError(domain: "Cause", code: 7, userInfo: told)
        let error = NSError(
            domain: "Some", code: 42, userInfo: told.merging([NSUnderlyingErrorKey: cause]) { $1 })
        #expect(ForecastError.classify(error).code == "unavailable, Some 42, underlying Cause 7")
        #expect(ForecastError.classify(tokenError(answer: place)).code
            == "not permitted, WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors 2")
        #expect(ForecastError.offline.code == "offline")
    }
}
