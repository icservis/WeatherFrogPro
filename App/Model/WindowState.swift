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
    /// The pages of a phone-sized window. In a wide one `places` is the list that moved the page aside.
    enum Page: Sendable, Hashable {
        case today, places, chart
    }

    var page = Page.today {
        didSet {
            guard page != oldValue else { return }
            leavePage()
            guard isWide else { return }
            // One thing stands in the place of the page, and the list that moves it aside has the page beside it.
            if page != .today { isShowingMap = false }
            if layout == .column, page != .places { isFinding = false }
        }
    }
    /// The search field of the places is active. It brings the places with it where they are not on show.
    var isFinding = false {
        didSet {
            guard isFinding != oldValue else { return }
            leavePage()
            if isFinding, layout == .column { page = .places }
        }
    }
    var isShowingSettings = false {
        // Not when they close: the page is still on the sheet while that goes down.
        didSet { if isShowingSettings, !oldValue { settingsStep = .settings } }
    }
    var settingsStep = SettingsStep.settings
    var isShowingMap = false {
        didSet { if isShowingMap, isWide { page = .today } }
    }
    /// Only on a phone.
    var isShowingWarnings = false
    var attention = Attention.hidden
    var layout = PageLayout.phone
    /// The person closed the list that stands beside the page in a large window.
    var hidesPlaces = false
    /// The list beside or over the page has a search, a new name or a change of its order under way, which Escape ends
    /// first.
    var isListBusy = false
    /// Somebody asked for new weather with a command, and it is on its way.
    private(set) var isRefreshing = false

    /// A raised sheet has picked up the frog of the page below, which then shows none.
    var isFrogOnSheet = false
    /// Where the page's frog holds its edge. Not observed: it changes with every point of scrolling.
    var pageFrog: (id: UUID, stand: FrogStand)? { frogs.last }
    /// In the order they came. While one page gives way to another there are two, and the one that goes is laid
    /// out once more after the other has come.
    @ObservationIgnored private var frogs: [(id: UUID, stand: FrogStand)] = []
    /// The strip of the open place in the list, or the one that was tapped, in the window. Not observed either.
    @ObservationIgnored var strip: (frame: CGRect, backdrop: Backdrop?)?
    /// Where the frog sat when the page before was left.
    @ObservationIgnored private(set) var lastFrog: (id: UUID, stand: FrogStand)?
    /// One page is on its way to another, see `PageTurn`.
    var isTurning = false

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

    /// The window is as wide as one of an iPad.
    private var isWide: Bool { layout == .column || layout == .places }

    /// The list stands beside the page and takes nothing from it. Closed, it comes only for a search.
    var hasPlacesOpen: Bool { layout == .places && (!hidesPlaces || isFinding) }
    var showsPlaces: Bool { hasPlacesOpen || page == .places }

    func togglePlaces() {
        if layout == .places {
            hidesPlaces = hasPlacesOpen
            isFinding = false
        } else {
            page = page == .places ? .today : .places
        }
    }

    /// As often as it is called: a finger that swipes the page back may press it as well.
    func closePlaces() {
        if showsPlaces { togglePlaces() }
    }

    /// The window got another width. The list stays where it was, beside the page or in its place.
    func arrange(_ new: PageLayout) {
        guard new != layout else { return }
        layout = new
        if new == .places, page == .places { page = .today }
        guard isWide else { return }
        if isShowingMap { page = .today }
        if isFinding, new == .column { page = .places }
    }

    func refresh(_ weather: WeatherModel) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        await weather.refresh()
        isRefreshing = false
    }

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

    private func leavePage() { lastFrog = pageFrog }

    /// - Parameter stand: `nil` when he is gone, or scrolled away.
    func setFrog(_ id: UUID, at stand: FrogStand?) {
        let index = frogs.firstIndex { $0.id == id }
        switch (index, stand) {
        case (let index?, let stand?): frogs[index].stand = stand
        case (let index?, nil): frogs.remove(at: index)
        case (nil, let stand?): frogs.append((id, stand))
        case (nil, nil): break
        }
    }

    #if DEBUG
    /// What the search looks for at first.
    static var askedTown: String? { UserDefaults.standard.string(forKey: "findTown") }

    @ObservationIgnored private var hasOpened = false

    /// `-showMap YES`, `-showPage settings|about|licence|credits` on a phone and `-showChart YES` in a wide window, once
    /// the window has its size. `-showPlaces YES` opens the list where it is not beside the page, `-findTown kol` the
    /// search in it, `-editPlaces YES` and `-renamePlace YES` what changes it.
    func openAsked(isPhone: Bool) {
        guard !hasOpened else { return }
        hasOpened = true
        let asked = UserDefaults.standard
        if asked.bool(forKey: "showMap") {
            isShowingMap = true
        } else if !isPhone, asked.bool(forKey: "showChart") {
            page = .chart
        } else if isPhone, let name = asked.string(forKey: "showPage") {
            isShowingSettings = true
            settingsStep = SettingsStep(rawValue: name) ?? .settings
        } else if Self.askedTown != nil {
            isFinding = true
        } else if layout != .places, ["showPlaces", "editPlaces", "renamePlace"].contains(where: asked.bool(forKey:)) {
            page = .places
        }
    }
    #endif
}
