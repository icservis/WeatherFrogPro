#if DEBUG
import SwiftUI
import WeatherFrogKit

/// What the launch arguments ask of the page "Weather on the road", which `-showRoad YES` opens. For pictures and
/// tests: all of it goes the way of a person's fingers, through the model and the sources of the build.
///
/// `-roadFrom <town>` and `-roadTo <town>` choose the first town that a search finds. Without the first one it is "My
/// location", see `-sampleLocation`. `-roadLeave 2026-12-29T19:30:00+01:00` leaves then. Once the road is there,
/// `-roadRead 2` reads its third stop and `-roadUp YES` pulls the sheet up.
struct RoadAsked: ViewModifier {
    let model: RoadModel
    let towns: TownList?
    let actions: RoadActions

    @State private var hasArrived = false

    func body(content: Content) -> some View {
        content
            .task {
                let asked = UserDefaults.standard
                if let leaving = asked.string(forKey: "roadLeave").flatMap({ try? Date($0, strategy: .iso8601) }) {
                    actions.leave(leaving)
                }
                if let from = await town("roadFrom") { actions.choose(from, .from) }
                if let to = await town("roadTo") { actions.choose(to, .to) }
            }
            .onChange(of: model.drive != nil) {
                guard model.drive != nil, !hasArrived else { return }
                hasArrived = true
                let asked = UserDefaults.standard
                if asked.object(forKey: "roadRead") != nil { actions.read(asked.integer(forKey: "roadRead")) }
                if asked.bool(forKey: "roadUp") { actions.show(.up) }
            }
    }

    private func town(_ key: String) async -> RoadEnd? {
        guard let name = UserDefaults.standard.string(forKey: key) else { return nil }
        return (try? await towns?.towns(matching: name))?.first.flatMap(Place.init(town:)).map(RoadEnd.place)
    }
}
#endif
