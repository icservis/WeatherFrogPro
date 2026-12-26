import CoreGraphics
import Observation
import WeatherFrogKit

/// How far Today was scrolled for a place, and how far its rim travelled then.
struct TodayRest {
    let place: Place.ID?
    let offset: CGFloat
    let travel: CGFloat
}

/// What one window is doing, shared with its menu commands.
@MainActor @Observable
final class WindowState {
    /// The pages of a phone-sized window.
    enum Page: Sendable, Hashable {
        case today, places, chart
    }

    var page = Page.today
    var isFinding = false
    var isShowingSettings = false
    var attention = Attention.hidden

    /// Where Today came to rest, so that it stands there again after another page or another width of
    /// the window. Not observed: nothing is drawn anew for it.
    @ObservationIgnored var todayRest: TodayRest?
}
