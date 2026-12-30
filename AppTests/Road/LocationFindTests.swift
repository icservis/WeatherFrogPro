import Foundation
import Testing
import WeatherFrogKit

/// "My location" of a drive. `-sampleLocation` stands in for the system, and it is the same for the whole process.
@MainActor @Suite(.serialized)
struct LocationFindTests {
    @Test func aPositionIsFoundAndKept() async throws {
        let (location, places) = models(answering: "prague")
        let place = try await location.find().get()
        #expect(place.id == Place.hereID)
        #expect(place == places.book.here?.place)
        // One found a moment ago is good enough.
        answer("denied")
        #expect(await location.find() == .success(place))
    }

    @Test(arguments: [("denied", LocationFailure.denied), ("off", .switchedOff), ("none", .notFound)])
    func whyThereIsNoneIsSaid(answer: String, failure: LocationFailure) async {
        #expect(await models(answering: answer).location.find() == .failure(failure))
    }

    @Test(.timeLimit(.minutes(1)))
    func aLookThatIsCancelledEnds() async throws {
        let (location, _) = models(answering: "looking")
        let find = Task { await location.find() }
        while !location.isLocating { try await Task.sleep(for: .milliseconds(5)) }
        location.cancel()
        #expect(await find.value == .failure(.cancelled))
    }

    @Test(.timeLimit(.minutes(1)), arguments: ["denied", "off", "restricted"])
    func aPlaceFoundBeforeGoesOnceTheWayIsBarred(answer text: String) async throws {
        let (location, places) = models(answering: "prague")
        _ = try await location.find().get()
        location.reviewPermission()
        #expect(places.book.here != nil && !location.isLocating)
        answer(text)
        location.reviewPermission()
        while places.book.here != nil { try await Task.sleep(for: .milliseconds(5)) }
        #expect(location.problem != nil)
    }

    private func models(answering text: String) -> (location: LocationModel, places: PlacesModel) {
        answer(text)
        let file = FileManager.default.temporaryDirectory.appending(path: "find-\(UUID().uuidString).json")
        let places = PlacesModel(store: PlaceStore(file: file), sample: PlaceBook())
        return (LocationModel(places: places, towns: nil), places)
    }

    /// Not written to disk.
    private func answer(_ text: String) {
        UserDefaults.standard.register(defaults: ["sampleLocation": text])
    }
}
