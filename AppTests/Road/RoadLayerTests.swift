import Testing
import WeatherFrogKit

struct RoadLayerTests {
    private let ground = RoadLayer.Ground(trace: 1, start: 0, isDark: false, hasOutline: false)

    @Test func theStretchesLieOnTheLightLine() throws {
        let drive = try #require(RoadSamples.drive(.normal))
        let layers = RoadLayer.all(of: drive, on: ground)
        #expect(layers.map(\.kind) == [.casing] + RoadStretch.all(of: drive).map { .stretch($0) })
        let contrast = RoadLayer.Ground(trace: 1, start: 0, isDark: false, hasOutline: true)
        #expect(RoadLayer.all(of: drive, on: contrast).map(\.kind).prefix(2) == [.outline, .casing])
    }

    /// The map puts a new line over all that were there.
    @Test func whenTheWeatherComesOnlyTheStretchesAreNew() throws {
        let coming = RoadLayer.all(of: try #require(RoadSamples.drive(.normal, .coming)), on: ground)
        let known = RoadLayer.all(of: try #require(RoadSamples.drive(.normal)), on: ground)
        #expect(coming.first == known.first)
        #expect(Set(coming.dropFirst()).isDisjoint(with: known.dropFirst()))
    }

    @Test(arguments: [
        RoadLayer.Ground(trace: 2, start: 0, isDark: false, hasOutline: false),
        .init(trace: 1, start: 0.5, isDark: false, hasOutline: false),
        .init(trace: 1, start: 0, isDark: true, hasOutline: false),
        .init(trace: 1, start: 0, isDark: false, hasOutline: true)
    ])
    func whereTheLightLineIsNewAllAre(_ other: RoadLayer.Ground) throws {
        let drive = try #require(RoadSamples.drive(.normal))
        #expect(Set(RoadLayer.all(of: drive, on: ground)).isDisjoint(with: RoadLayer.all(of: drive, on: other)))
    }
}
