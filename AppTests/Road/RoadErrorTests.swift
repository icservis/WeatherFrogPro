import MapKit
import Testing
import WeatherFrogKit

/// Errors made by hand, as the map service cannot be asked here.
struct RoadErrorTests {
    @Test(arguments: [
        (MKError.Code.directionsNotFound, RoadError.noRoad), (.placemarkNotFound, .noRoad),
        (.loadingThrottled, .tooMany), (.serverFailure, .unavailable(detail: "MKErrorDomain 2")),
        (.unknown, .unavailable(detail: "MKErrorDomain 1")), (.decodingFailed, .unavailable(detail: "MKErrorDomain 6")),
    ])
    func theMapServiceSaysWhatIsWrong(code: MKError.Code, expected: RoadError) {
        #expect(RoadError(MKError(code)) == expected)
        // As it comes from Objective-C.
        #expect(RoadError(NSError(domain: MKErrorDomain, code: Int(code.rawValue))) == expected)
    }

    @Test(arguments: [
        (URLError.Code.notConnectedToInternet, RoadError.offline), (.timedOut, .offline), (.cancelled, .cancelled),
        (.badServerResponse, .unavailable(detail: "NSURLErrorDomain -1011")),
    ])
    func theNetworkSaysWhatIsWrong(code: URLError.Code, expected: RoadError) {
        #expect(RoadError(NSError(domain: NSURLErrorDomain, code: code.rawValue)) == expected)
    }

    /// As the service answered for New York, Reykjavík and the middle of the sea from Prague.
    @Test(arguments: [16, 8, 7])
    func aRoadOverTheSeaIsNoRoad(answer: Int) {
        func error(_ code: MKError.Code, _ answer: Int) -> NSError {
            NSError(domain: MKErrorDomain, code: Int(code.rawValue), userInfo: ["MKDirectionsErrorCode": answer])
        }
        #expect(RoadError(error(.serverFailure, answer)) == .noRoad)
        // What is not known to mean that stays what it is.
        #expect(RoadError(error(.serverFailure, 1)) == .unavailable(detail: "MKErrorDomain 2"))
        #expect(RoadError(error(.loadingThrottled, answer)) == .tooMany)
    }

    /// Without a network the service may also say that there is no road.
    @Test(arguments: [MKError.Code.serverFailure, .directionsNotFound, .unknown])
    func theNetworkBehindItCounts(code: MKError.Code) {
        let network = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        let error = NSError(
            domain: MKErrorDomain, code: Int(code.rawValue), userInfo: [NSUnderlyingErrorKey: network])
        #expect(RoadError(error) == .offline)
    }

    @Test func goingAwayIsNoFault() {
        #expect(RoadError(CancellationError()) == .cancelled)
    }

    /// The message of the service may name the place, so only domain and code are kept.
    @Test func noPlaceIsKept() {
        let error = NSError(domain: "Test", code: 7, userInfo: [NSLocalizedDescriptionKey: "50.09, 14.42"])
        #expect(RoadError(error) == .unavailable(detail: "Test 7"))
    }
}
