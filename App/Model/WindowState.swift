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

/// What is open in the rows of Today for a place. It outlives the page, as when the phone lies on its side or the
/// window gets another width.
@MainActor
final class RowsRest {
    let place: Place.ID
    /// The start of the day that is open in the ten days.
    var day: Date?
    /// The hour the strip was swiped to, or `nil` at its beginning.
    var hour: Date?

    init(place: Place.ID) { self.place = place }
}

/// What a map showed after somebody moved it.
struct MapSight: Hashable, Sendable {
    var middle: Coordinate
    var pointsPerDegree: Double

    /// The same map, as far as anybody can see.
    func isLike(_ other: MapSight) -> Bool {
        let way = max(
            abs(middle.latitude - other.middle.latitude),
            abs((middle.longitude - other.middle.longitude).remainder(dividingBy: 360)))
        return way * pointsPerDegree < 4 && abs(pointsPerDegree / other.pointsPerDegree - 1) < 0.02
    }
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

extension PageLayout {
    /// Without a place the list would stand there with nothing but the ways to one that the page has as well.
    func arranged(hasPlaces: Bool) -> PageLayout { self == .places && !hasPlaces ? .column : self }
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
            // Other pages also change under the road, where one comes back to them.
            if page == .chart { isShowingRoad = false }
            if page == .places, !isFinding { beginPlaces() }
            if !showsPlaces { removed = nil }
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
            guard isFinding else { return findWords = "" }
            searches += 1
            removed = nil
            if page != .places { beginPlaces() }
            // They would lie over the search, which then takes the keys unseen.
            (isShowingSettings, isShowingRoad) = (false, false)
            if layout == .column { page = .places }
            guard !isWide else { return }
            // So would these on a phone.
            if page == .chart { page = .today }
            (isShowingMap, isShowingWarnings) = (false, false)
        }
    }
    /// How many there were. A list that is called back while it goes sees no other change.
    @ObservationIgnored private(set) var searches = 0
    /// What was typed there. A phone that is turned makes its page anew. Not observed: the search has its own.
    @ObservationIgnored var findWords = ""
    /// The pin that gets a new name in the list of a phone.
    var renaming: Place? {
        didSet { newName = nil }
    }
    /// What was typed for it.
    @ObservationIgnored var newName: String?
    /// The place that was taken off the list last, until that is left or a while has passed. See `UndoCapsule`.
    var removed: RemovedPlace?
    /// The order of that list is being changed.
    var isEditingPlaces = false
    var isShowingSettings = false {
        // Not when they close: the page is still on the sheet while that goes down.
        didSet {
            guard isShowingSettings else { return }
            if !oldValue { settingsStep = .settings }
            isShowingRoad = false
        }
    }
    var settingsStep = SettingsStep.settings
    var isShowingMap = false {
        didSet {
            if isShowingMap { isShowingRoad = false } else { (pin, mapSight) = (nil, nil) }
            guard isShowingMap, isWide else { return }
            page = .today
            isFinding = false
        }
    }
    /// That of the map while it is open. A phone that is turned makes the map anew. Not observed: the map has it.
    @ObservationIgnored var pin: PinModel?
    /// `nil` until somebody moves the map.
    @ObservationIgnored var mapSight: MapSight?
    /// Only on a phone.
    var isShowingWarnings = false {
        didSet { if isShowingWarnings { isShowingRoad = false } }
    }
    /// The page "Weather on the road" lies over all of the window, whatever its size. The page below stays as it is,
    /// also the list with what is under way in it. What has a place over that page goes, or it would come back later.
    var isShowingRoad = false {
        didSet {
            guard isShowingRoad, !oldValue else { return }
            (isFinding, isShowingSettings, isShowingMap, isShowingWarnings) = (false, false, false, false)
            if page == .chart { page = .today }
        }
    }
    var attention = Attention.hidden
    /// How often the computer woke up. What has run out meanwhile is asked for again.
    var wakes = 0
    var layout = PageLayout.phone
    /// The person closed the list that stands beside the page in a large window.
    var hidesPlaces = false {
        didSet { if !showsPlaces { removed = nil } }
    }
    /// The list beside or over the page has a search, a new name or a change of its order under way, which Escape ends
    /// first.
    var isListBusy = false
    /// The list that is on show came with another width of the window. Nobody asked for it, so a chart keeps the keys.
    @ObservationIgnored private(set) var isListFromWidth = false
    /// Where the words of that list stand on the sky, for what falls there.
    private(set) var listWords: (list: UUID, places: [CGRect])?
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
    @ObservationIgnored var strip: (frame: CGRect, sky: SkyWeather?, aside: CGVector)?
    /// Where the frog sat when the page before was left.
    @ObservationIgnored private(set) var lastFrog: (id: UUID, stand: FrogStand)?
    /// Where he sits on the page that comes. The first one: with its last place gone, the list that goes gets
    /// another one, too.
    var nextFrog: FrogStand? { frogs.first { $0.id != lastFrog?.id }?.stand }
    /// The pages of Today whose edge is still on its way from where the page before was left. Not observed.
    @ObservationIgnored var arriving: Set<UUID> = []
    /// One page is on its way to another, see `PageTurn`.
    var isTurning = false
    /// The page on its way has no weather yet. What comes in the meantime waits until it has arrived, for it would
    /// change the sky, the paper and the end of the way under it.
    var opensWithoutWeather = false

    /// What stands on the screen, for the page that comes in its place. Not observed: read once by that page.
    @ObservationIgnored var departure: (page: UUID, look: Departure)?
    /// The last weather that was shown, also after another page.
    @ObservationIgnored var lastSky: PageSky?

    /// What is over the page now, for the buttons at its foot. Kept until the next page says otherwise, so that
    /// they never go through a colour in between.
    var pageSky: PageSky?

    /// The place that the sky of the wide page is about: the one before while nothing is told yet of a new one.
    /// `nil` until the page has told something.
    var skyPlace: Place.ID?

    /// The page's sky can be seen through the strip of that place.
    func hasSky(of place: Place.ID?) -> Bool { skyPlace == nil || skyPlace == place }

    /// Where Today came to rest, so that it stands there again after another page or another width of
    /// the window. Not observed: nothing is drawn anew for it.
    @ObservationIgnored var todayRest: TodayRest?

    /// The same for what is open there.
    @ObservationIgnored private var rowsRest: RowsRest?

    /// That of a place, where nothing is open at first.
    func rowsRest(for place: Place.ID) -> RowsRest {
        if let rowsRest, rowsRest.place == place { return rowsRest }
        let rest = RowsRest(place: place)
        rowsRest = rest
        return rest
    }

    /// The window is as wide as one of an iPad.
    private var isWide: Bool { layout == .column || layout == .places }

    /// The list stands beside the page and takes nothing from it. Closed, it comes only for a search.
    var hasPlacesOpen: Bool { layout == .places && (!hidesPlaces || isFinding) }
    /// On its side a phone keeps its own order: a search brings the list from any page, and a map lies over it.
    var showsPlaces: Bool {
        guard layout == .chart else { return hasPlacesOpen || page == .places }
        return !isShowingMap && (page == .places || isFinding)
    }

    func togglePlaces() {
        isListFromWidth = false
        if isShowingRoad {
            isShowingRoad = false
            // It could not be seen under the road, so it is the list that is asked for.
            if showsPlaces { return }
        }
        // They would lie over what changes.
        isShowingSettings = false
        if layout == .places {
            hidesPlaces = hasPlacesOpen
            isFinding = false
        } else if layout == .chart {
            page = showsPlaces ? .today : .places
            (isFinding, isShowingMap) = (false, false)
        } else {
            page = page == .places ? .today : .places
        }
    }

    /// With a menu command, so it may be asked for over anything.
    func toggleChart() {
        guard page != .chart else { return page = .today }
        (isFinding, isShowingSettings, isShowingMap, isShowingWarnings) = (false, false, false, false)
        // The road goes with it.
        page = .chart
    }

    /// Brings the weather of a chosen place to the front where it and the list do not both fit. A chart beside the list
    /// goes on with that place.
    func showWeather() {
        if !hasPlacesOpen || page != .chart { page = .today }
        (isShowingMap, isShowingRoad) = (false, false)
    }

    /// A chart waits through a short gap, as when another place is chosen beside it. Once the page tells why there is
    /// no weather, it is closed, and what comes later is shown on Today.
    /// - Parameter sentence: what the page says in the place of the weather, or `nil` with weather and in the first
    ///   moment without.
    func pageTells(_ sentence: String?) {
        if sentence != nil, page == .chart { page = .today }
    }

    /// Counts the links that were followed, for what a page has open or under way of its own.
    private(set) var followed = 0

    /// Leaves Today alone on the page. The list beside it stays.
    func closeAll(keepsWarnings: Bool) {
        followed += 1
        // The place that comes was not tapped in the list.
        strip = nil
        isFinding = false
        beginPlaces()
        (isShowingSettings, isShowingMap, isShowingRoad) = (false, false, false)
        if !keepsWarnings { isShowingWarnings = false }
        page = .today
    }

    /// The list of a phone stands there with nothing under way in it and nothing over it.
    var isListAtRest: Bool {
        page == .places && !isFinding && renaming == nil && !isShowingMap && !isShowingSettings && !isShowingRoad
    }

    /// As often as it is called: the second of two quick taps may come before the list is drawn.
    func openPlaces() {
        if !showsPlaces { togglePlaces() }
    }

    /// As often as it is called: a finger that swipes the page back may press it as well.
    func closePlaces() {
        if showsPlaces { togglePlaces() }
    }

    /// The window got another width. The list stays where it was, beside the page or in its place, and one with
    /// something under way in it comes along to the other.
    func arrange(_ new: PageLayout) {
        guard new != layout else { return }
        layout = new
        isListFromWidth = true
        if new == .places, page == .places {
            if isListBusy { hidesPlaces = false }
            page = .today
        }
        if !showsPlaces { removed = nil }
        guard isWide else { return }
        if isShowingMap {
            page = .today
            isFinding = false
        }
        if new == .column, isFinding || isListBusy, !isShowingMap { page = .places }
    }

    /// - Parameter places: `nil` when the list goes. Another one may have come by then, whose words stay.
    func setListWords(_ list: UUID, _ places: [CGRect]?) {
        if let places {
            listWords = (list, places)
        } else if listWords?.list == list {
            listWords = nil
        }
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
        isFinding || isShowingSettings || isShowingMap || isShowingWarnings || isShowingRoad || page == .places
    }

    private func leavePage() { lastFrog = pageFrog }

    /// The list of a phone comes as it is at rest. What was under way in it only outlives turning the phone.
    private func beginPlaces() { (renaming, isEditingPlaces) = (nil, false) }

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
    /// search in it, `-editPlaces YES` and `-renamePlace YES` what changes it. `-showRoad YES` opens the weather on the
    /// road, see `RoadAsked` for what goes with it.
    func openAsked(isPhone: Bool) {
        guard !hasOpened else { return }
        hasOpened = true
        let asked = UserDefaults.standard
        if asked.bool(forKey: "showRoad") {
            isShowingRoad = true
        } else if asked.bool(forKey: "showMap") {
            isShowingMap = true
        } else if !isPhone, asked.bool(forKey: "showChart") {
            page = .chart
        } else if isPhone, let name = asked.string(forKey: "showPage") {
            isShowingSettings = true
            settingsStep = SettingsStep(rawValue: name) ?? .settings
        } else if let town = Self.askedTown {
            findWords = town
            isFinding = true
        } else if layout != .places, ["showPlaces", "editPlaces", "renamePlace"].contains(where: asked.bool(forKey:)) {
            page = .places
        }
    }
    #endif
}
