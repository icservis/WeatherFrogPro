import CoreGraphics
import WeatherFrogKit

/// The words on the sky of a page without weather.
struct SceneWords: Hashable {
    /// The place, when the page is about one.
    var name: String?
    var sentence: String?
    /// Room for the round button beside them.
    var hasButton = false
}

/// What the page that is on the screen looks like without its numbers, for the page that comes in its place and
/// begins there. Numbers are never handed on, so none can outlive its forecast.
struct Departure: Equatable {
    var sky: PageSky
    var words: SceneWords?
    var sign: SignStand?
    var place: Place.ID?
    /// `nil` without weather, or while none is known.
    var air: SkyStand?
}

/// A page's own start: what stood there before, and where that page's frog held his edge.
struct Arrival {
    let from: Departure
    let stand: FrogStand
    /// What of its words and its sign still holds here: of another place nothing, only the new name.
    let words: SceneWords?
    let sign: SignStand?

    /// `nil` when nothing on the screen can be gone on from.
    @MainActor
    init?(in window: WindowState, place: Place.ID?, name: String?) {
        guard let from = window.departure?.look, let stand = window.pageFrog?.stand else { return nil }
        self.from = from
        self.stand = stand
        let isSamePlace = from.place == place
        words = isSamePlace ? from.words : SceneWords(name: name)
        sign = isSamePlace ? from.sign : nil
    }

    /// The stage of the new page with the rim and the frog of the old one.
    func begin(_ stage: Stage, isMirrored: Bool) -> Stage {
        var stage = stage
        stage.lowered += stand.rim - stage.rim
        stage.frogLeft = stand.onPage(stage.size.width, beside: stage.sides, isMirrored: isMirrored).x
        stage.frogWidth = stand.width
        return stage
    }
}
