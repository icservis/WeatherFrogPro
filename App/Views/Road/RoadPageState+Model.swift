import Foundation
import WeatherFrogKit

extension RoadPageState {
    /// What the page shows of a drive that is looked for in a window of the app.
    @MainActor init(_ model: RoadModel, book: PlaceBook, now: Date, rest: RoadStage.Rest) {
        self.init(
            search: model.search, from: model.from, to: model.to, drive: model.drive, here: book.here?.place,
            places: book.pinned + book.recent.map(\.place), now: now, rest: rest)
    }
}
