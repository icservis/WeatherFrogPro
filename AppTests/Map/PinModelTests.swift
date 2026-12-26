import Foundation
import Testing
import WeatherFrogKit

@MainActor
struct PinModelTests {
    private let places = PlacesModel(
        store: PlaceStore(file: FileManager.default.temporaryDirectory.appending(path: "pin-\(UUID()).json")),
        sample: PlaceBook())

    private func model() throws -> PinModel { PinModel(places: places, towns: try TownList()) }

    /// Near Merano in the mountains, and in the middle of the Atlantic.
    private static let hills = (latitude: 46.62, longitude: 10.9)
    private static let sea = (latitude: 47.0, longitude: -20.0)

    private func place(_ model: PinModel) throws -> Place {
        guard case .set(let place) = model.step else {
            Issue.record("not set but \(model.step)")
            throw CancellationError()
        }
        return place
    }

    @Test func aPinIsNamedAfterTheNearestTown() async throws {
        let model = try model()
        #expect(model.step == .empty && model.named == nil)
        model.mark(latitude: Self.hills.latitude, longitude: Self.hills.longitude)
        #expect(model.step == .finding && model.named == nil)
        await model.describe()
        #expect(try place(model).unnamedPinName(locale: Locale(identifier: "en")).hasPrefix("Near "))
    }

    @Test func farFromAnyTownItSaysWhereItIs() async throws {
        let model = try model()
        model.mark(latitude: Self.sea.latitude, longitude: Self.sea.longitude)
        await model.describe()
        #expect(try place(model).unnamedPinName(locale: Locale(identifier: "en")) == "47.00° N, 20.00° W")
    }

    @Test(arguments: [(200.0, -160.0), (-200, 160), (380, 20), (14.42, 14.42)])
    func aMapThatWentAroundTheWorldCountsOn(longitude: Double, expected: Double) throws {
        let model = try model()
        model.mark(latitude: 10, longitude: longitude)
        #expect(model.marked == Coordinate(latitude: 10, longitude: expected))
    }

    @Test func anotherTapMovesThePinAndKeepsTheTypedName() async throws {
        let model = try model()
        model.mark(latitude: Self.hills.latitude, longitude: Self.hills.longitude)
        await model.describe()
        let first = try place(model)
        model.name = " Hut "
        model.mark(latitude: Self.sea.latitude, longitude: Self.sea.longitude)
        // The old town must not stand under the new point.
        #expect(model.step == .finding)
        await model.describe()
        #expect(try place(model).id != first.id)
        #expect(model.named?.kind == .pin(id: try pinID(model), name: "Hut", near: nil))
    }

    @Test func aTapOnTheSameSpotChangesNothing() async throws {
        let model = try model()
        model.mark(latitude: 47, longitude: -20)
        await model.describe()
        let step = model.step
        model.mark(latitude: 47.001, longitude: -20.001)
        #expect(model.step == step)
    }

    @Test func aKeptPinIsInTheListAtOnceAndTakesALaterName() async throws {
        let model = try model()
        model.mark(latitude: Self.sea.latitude, longitude: Self.sea.longitude)
        await model.describe()
        model.pin()
        let kept = try #require(places.book.pinned.first)
        guard case .kept = model.step else {
            Issue.record("not kept")
            return
        }
        #expect(model.isPin(kept))
        model.name = "Boat"
        model.keepName()
        #expect(places.book.pinned.map(PlaceText.name) == ["Boat"])
        // Asking again does not put it there twice.
        model.pin()
        #expect(places.book.pinned.count == 1)
    }

    @Test func theNextPinLeavesTheKeptOneItsName() async throws {
        let model = try model()
        model.mark(latitude: Self.sea.latitude, longitude: Self.sea.longitude)
        await model.describe()
        model.pin()
        model.name = "Boat"
        model.mark(latitude: Self.hills.latitude, longitude: Self.hills.longitude)
        #expect(places.book.pinned.map(PlaceText.name) == ["Boat"])
        #expect(model.name.isEmpty && model.step == .finding)
        await model.describe()
        model.keepName()
        #expect(places.book.pinned.map(PlaceText.name) == ["Boat"])
    }

    @Test func aNameIsNotKeptForAPinThatIsNot() async throws {
        let model = try model()
        model.mark(latitude: Self.sea.latitude, longitude: Self.sea.longitude)
        await model.describe()
        model.name = "Boat"
        model.keepName()
        #expect(places.all.isEmpty)
    }

    private func pinID(_ model: PinModel) throws -> UUID {
        guard case .pin(let id, _, _) = try place(model).kind else { throw CancellationError() }
        return id
    }
}
