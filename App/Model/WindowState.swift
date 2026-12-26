import CoreGraphics
import Foundation
import Observation
import WeatherFrogKit

/// How far Today was scrolled for a place, and how far its rim travelled then.
struct TodayRest {
    let place: Place.ID?
    let offset: CGFloat
    let travel: CGFloat
}

/// Where the chart of a place stands. It outlives the page, which goes while there is no valid weather.
@MainActor
final class HourRest {
    let place: Place.ID
    var walk = HourWalk()

    init(place: Place.ID) { self.place = place }
}

/// The pages of the settings on a phone, which change in place on one sheet.
enum SettingsStep: String, CaseIterable, Sendable {
    case settings, about, licence, credits

    /// One step up, or `nil` where only the way out is left.
    var back: SettingsStep? {
        switch self {
        case .settings: nil
        case .about: .settings
        case .licence, .credits: .about
        }
    }
}

/// What one window is doing, shared with its menu commands.
@MainActor @Observable
final class WindowState {
    /// The pages of a phone-sized window.
    enum Page: Sendable, Hashable {
        case today, places, chart
    }

    var page = Page.today
    /// On a phone the places with their search field active, elsewhere the search on a sheet of its own.
    var isFinding = false
    var isShowingSettings = false {
        // Not when they close: the page is still on the sheet while that goes down.
        didSet { if isShowingSettings, !oldValue { settingsStep = .settings } }
    }
    var settingsStep = SettingsStep.settings
    /// These two only on a phone.
    var isShowingMap = false
    var isShowingWarnings = false
    var attention = Attention.hidden

    /// A raised sheet has picked up the frog of the page below, which then shows none.
    var isFrogOnSheet = false
    /// Where the page's frog holds its edge. Not observed: it changes with every point of scrolling.
    @ObservationIgnored var pageFrog: (id: UUID, stand: FrogStand)?

    /// What stands on the screen, for the page that comes in its place. Not observed: read once by that page.
    @ObservationIgnored var departure: (page: UUID, look: Departure)?
    /// The last weather that was shown, also after another page.
    @ObservationIgnored var lastSky: PageSky?

    /// What is over the page now, for the buttons at its foot. Kept until the next page says otherwise, so that
    /// they never go through a colour in between.
    var pageSky: PageSky?

    /// Where Today came to rest, so that it stands there again after another page or another width of
    /// the window. Not observed: nothing is drawn anew for it.
    @ObservationIgnored var todayRest: TodayRest?

    /// The hour that is read in the chart. Not observed: the chart keeps its own.
    @ObservationIgnored private var hourRest: HourRest?

    /// That of a place, which begins at Now.
    func hourRest(for place: Place.ID) -> HourRest {
        if let hourRest, hourRest.place == place { return hourRest }
        let rest = HourRest(place: place)
        hourRest = rest
        return rest
    }

    /// The chart was closed. The page that goes keeps the old one, for it may still roll on.
    func forgetHour() { hourRest = nil }

    /// Something lies over the pages of a phone, or takes their place.
    var isCovered: Bool { isSceneCovered || page == .chart }

    /// The same for a page without weather: over that one there is no chart, even if the window comes back to it.
    var isSceneCovered: Bool {
        isFinding || isShowingSettings || isShowingMap || isShowingWarnings || page == .places
    }

    #if DEBUG
    @ObservationIgnored private var hasOpened = false

    /// `-showMap YES` and `-showPage settings|about|licence|credits` once the window has the size of a phone.
    func openAsked() {
        guard !hasOpened else { return }
        hasOpened = true
        let asked = UserDefaults.standard
        if asked.bool(forKey: "showMap") {
            isShowingMap = true
        } else if let name = asked.string(forKey: "showPage") {
            isShowingSettings = true
            settingsStep = SettingsStep(rawValue: name) ?? .settings
        }
    }
    #endif
}
