import Foundation
import Testing
import WeatherFrogKit

@MainActor
struct LinkTests {
    // MARK: The post

    @Test func theLastLinkIsFollowedOnce() {
        let post = LinkPost()
        #expect(post.take() == nil)
        post.receive(PlaceLink(place: "town-1"))
        post.receive(PlaceLink(place: "town-2", page: .warnings))
        #expect(post.take() == PlaceLink(place: "town-2", page: .warnings))
        #expect(post.take() == nil && post.link == nil)
    }

    // MARK: What closes

    @Test(arguments: [PageLayout.phone, .chart, .column, .places], [WindowState.Page.today, .places, .chart])
    func todayIsLeftAlone(_ layout: PageLayout, _ page: WindowState.Page) throws {
        for open in Open.allCases {
            let window = WindowState()
            window.arrange(layout)
            window.page = page
            try open.apply(to: window)
            window.closeAll(keepsWarnings: false)
            #expect(window.page == .today && !window.isCovered && window.renaming == nil && !window.isEditingPlaces)
            #expect(window.newName == nil && window.findWords.isEmpty && window.strip == nil)
            // Only the list that stands beside the page stays.
            #expect(window.showsPlaces == (layout == .places))
            #expect(window.followed == 1)
        }
    }

    @Test func aListThatWasClosedDoesNotComeBack() {
        let window = WindowState()
        window.arrange(.places)
        window.hidesPlaces = true
        window.isFinding = true
        window.closeAll(keepsWarnings: false)
        #expect(!window.showsPlaces)
    }

    @Test func theWarningsAskedForAgainStay() {
        let window = WindowState()
        window.isShowingWarnings = true
        window.closeAll(keepsWarnings: true)
        #expect(window.isShowingWarnings)
        window.closeAll(keepsWarnings: false)
        #expect(!window.isShowingWarnings)
    }

    enum Open: CaseIterable {
        case nothing, search, settings, map, warnings, newName, order

        @MainActor func apply(to window: WindowState) throws {
            switch self {
            case .nothing: break
            case .search: (window.isFinding, window.findWords) = (true, "kol")
            case .settings: window.isShowingSettings = true
            case .map: window.isShowingMap = true
            case .warnings: window.isShowingWarnings = true
            case .newName:
                window.renaming = Place(
                    kind: .pin(id: UUID(), name: nil, near: nil),
                    coordinate: try #require(Coordinate(latitude: 50, longitude: 14)))
                window.newName = "Garden"
            case .order: window.isEditingPlaces = true
            }
        }
    }

    // MARK: The warnings

    @Test func theWarningsOpenOnceThePageStandsStill() {
        let wish = WarningsWish(place: "town-1")
        #expect(step(wish, hasWarnings: nil) == .waits)
        #expect(step(wish, hasWarnings: true, isMoving: true) == .waits)
        #expect(step(wish, hasWarnings: true) == .opens)
    }

    @Test func anOlderForecastIsAskedForOnce() {
        var wish = WarningsWish(place: "town-1")
        #expect(step(wish, hasWarnings: false) == .asks("town-1"))
        wish.hasAsked = true
        #expect(step(wish, hasWarnings: false) == .ends)
        #expect(step(wish, hasWarnings: true) == .opens)
    }

    @Test(arguments: [nil, false, true])
    func whoeverHasGoneOnIsNotCalledBack(_ hasWarnings: Bool?) {
        let wish = WarningsWish(place: "town-1")
        #expect(step(wish, shown: "town-2", hasWarnings: hasWarnings) == .ends)
        #expect(step(wish, shown: nil, hasWarnings: hasWarnings) == .ends)
        #expect(step(wish, hasWarnings: hasWarnings, isCovered: true) == .ends)
    }

    /// Before there is weather its size may not be known.
    @Test func aWideWindowOpensNoPageForThem() {
        let wish = WarningsWish(place: "town-1")
        #expect(step(wish, hasPage: false, hasWarnings: nil) == .waits)
        #expect(step(wish, hasPage: false, hasWarnings: false) == .ends)
        #expect(step(wish, hasPage: false, hasWarnings: true) == .ends)
    }

    private func step(
        _ wish: WarningsWish, shown: Place.ID? = "town-1", hasPage: Bool = true, hasWarnings: Bool?,
        isMoving: Bool = false, isCovered: Bool = false
    ) -> WarningsWish.Step {
        wish.step(
            shown: shown, hasPage: hasPage, hasWarnings: hasWarnings, isMoving: isMoving, isCovered: isCovered)
    }

    // MARK: Alerts

    @Test(arguments: [
        "http://example.com", "file:///etc/hosts", "tel:112", "javascript:alert(1)", "prefs:root=General",
        "weatherfrog://settings/town-1", "otherapp://today/town-1", "example.com",
    ])
    func nothingElseIsOpened(_ text: String) throws {
        #expect(AlertLink(try #require(URL(string: text))) == nil)
    }

    @Test func anAlertOpensTheAgencyOrAPlace() throws {
        let page = try #require(URL(string: "https://example.com/warning"))
        #expect(AlertLink(page) == .agency(page))
        let link = PlaceLink(place: "town-1", page: .warnings)
        #expect(AlertLink(try #require(link.url)) == .place(link))
    }

    /// The page has to be a safe one. Otherwise the words stand in the app.
    @Test func aWarningWithoutASafePageLeadsToThePlace() throws {
        for (text, expected) in [
            ("https://example.com/warning", "https://example.com/warning"),
            ("http://example.com/warning", "weatherfrog://warnings/town-1"),
        ] {
            let warning = OfficialWarning(
                agency: "Agency", summary: "Wind", region: nil, severity: .severe,
                detailsURL: try #require(URL(string: text)))
            let now = Date(timeIntervalSince1970: 1_800_000_000)
            let forecast = Forecast(
                place: try #require(Coordinate(latitude: 50, longitude: 14)), fetchedAt: now, current: nil, hours: nil,
                days: nil, warnings: Expiring(
                    WarningReport(coverage: .available, warnings: [warning]), expires: now.addingTimeInterval(3600)))
            let alert = try #require(WeatherAlert.next(in: forecast, now: now))
            #expect(alert.tapLink(at: "town-1")?.absoluteString == expected)
        }
    }
}
