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
        let token = NSError(domain: "WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors", code: 2)
        #expect(ForecastError.classify(token)
            == .notPermitted(detail: "WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors 2"))
    }

    @Test func theReasonIsFoundWhenWrapped() {
        let token = NSError(domain: "WDSJWTAuthenticator", code: 7)
        let wrapped = NSError(domain: "Outer", code: 1, userInfo: [NSUnderlyingErrorKey: token])
        #expect(ForecastError.classify(wrapped) == .notPermitted(detail: "Outer 1, underlying WDSJWTAuthenticator 7"))

        let twice = NSError(
            domain: "Top", code: 3,
            userInfo: [NSUnderlyingErrorKey: NSError(
                domain: "Middle", code: 2, userInfo: [NSUnderlyingErrorKey: URLError(.timedOut)])])
        #expect(ForecastError.classify(twice) == .offline)
    }

    @Test func anythingElseIsUnavailableWithDomainAndCode() {
        #expect(ForecastError.classify(NSError(domain: "Some", code: 42)) == .unavailable(detail: "Some 42"))
        #expect(ForecastError.classify(URLError(.badServerResponse))
            == .unavailable(detail: "NSURLErrorDomain -1011"))
    }
}
