import XCTest

/// The audit of every page of the phone. Runs once for each look below, never by itself.
@MainActor
class PageAudits: XCTestCase {
    var look: Look { .light }

    override class var defaultTestSuite: XCTestSuite {
        self == PageAudits.self ? XCTestSuite(name: "PageAudits") : super.defaultTestSuite
    }

    override func setUp() async throws {
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    private func today(_ mood: String, _ page: AuditedPage) throws {
        let walk = Walk(look, ["-sampleMood", mood])
        try walk.arrive(walk.button(.places))
        try audit(walk, page)
    }

    func testTodayInSun() throws { try today("sun", .sun) }
    func testTodayInHeat() throws { try today("heat", .heat) }
    func testTodayAtNight() throws { try today("clearNight", .clearNight) }
    func testTodayInRain() throws { try today("rain", .rain) }
    func testTodayInFrost() throws { try today("frost", .frost) }
    func testTodayWithWarning() throws { try today("severe", .severe) }

    func testTodayScrolled() throws {
        let walk = Walk(look)
        try walk.arrive(walk.button(.places))
        walk.app.swipeUp()
        try walk.arrive(walk.days(.collapsed).element(boundBy: 2))
        try audit(walk, .days)
        try walk.scroll(to: walk.app.links[Word.sources.text(look)])
        try walk.arrive(walk.app.links[Word.sources.text(look)])
        try audit(walk, .foot)
    }

    func testOpenedDay() throws {
        let walk = Walk(look)
        try walk.openDay()
        try audit(walk, .day)
    }

    func testChart() throws {
        let walk = Walk(look)
        try walk.openChart()
        try audit(walk, .chart)
        walk.app.swipeLeft()
        try walk.arrive(walk.button(.now))
        try audit(walk, .chartLater)
    }

    func testPlaces() throws {
        let walk = Walk(look, ["-samplePlaces", "moods"])
        try walk.openPlaces()
        try audit(walk, .places)
    }

    func testEditedPlaces() throws {
        let walk = Walk(look, ["-samplePlaces", "moods"])
        try walk.edit()
        try audit(walk, .edit)
    }

    func testSearch() throws {
        let walk = Walk(look)
        // Not any word: on some lists, such as that of "Spring" in Czech, the system's audit never comes to an end.
        try walk.search("Brno")
        try walk.arrive(walk.button(from: "Brno"))
        try audit(walk, .search)
    }

    func testMap() throws {
        let walk = Walk(look)
        try walk.openMap()
        try audit(walk, .map)
        try walk.tap(walk.button(.middleOfMap))
        try walk.arrive(walk.button(.showWeather))
        try audit(walk, .mapPin)
    }

    func testRoad() throws {
        let walk = Walk(look, ["-sampleMood", "sun", "-sampleLocation", "prague"])
        try walk.openRoad()
        try audit(walk, .road)
        try walk.tap(walk.button(from: "Oslo"))
        if look == .largestText {
            // The sheet has all of it at once then, and scrolls.
            try walk.arrive(walk.button(.dayOfLeaving))
            return try audit(walk, .drive)
        }
        try walk.arrive(walk.button(.showDrive))
        try audit(walk, .drive)
        try walk.tap(walk.button(.showDrive))
        try walk.arrive(walk.button(.hideDrive))
        try audit(walk, .driveUp)
    }

    func testWarningsInFull() throws {
        // An alert left on by an earlier walk would lay the system's banner over the page.
        let walk = Walk(look, ["-sampleMood", "rain", "-sampleWarnings", "3", "-sample.alertsOn", "NO"])
        try walk.openWarnings()
        try audit(walk, .warnings)
    }

    func testSettings() throws {
        let walk = Walk(look)
        try walk.openSettings()
        try audit(walk, .settings)
        try walk.scroll(to: walk.button(.about))
        try walk.arrive(walk.button(.about))
        try audit(walk, .settingsFoot)
    }

    func testAbout() throws {
        let walk = Walk(look)
        try walk.openAbout()
        try audit(walk, .about)
    }

    func testLicence() throws {
        let walk = Walk(look)
        try walk.openLicence()
        try audit(walk, .licence)
    }

    func testCredits() throws {
        let walk = Walk(look)
        try walk.openCredits()
        try audit(walk, .credits)
    }

    func testFirstStart() throws {
        let walk = Walk(look, ["-samplePlaces", "none"])
        try walk.arrive(walk.words(.welcome))
        try audit(walk, .start)
    }

    func testLoading() throws {
        let walk = Walk(look, ["-place", "prague", "-sampleDelay", "600"])
        try walk.arrive(walk.words(.loading))
        try audit(walk, .loading)
    }

    func testNoInternet() throws {
        let walk = Walk(look, ["-place", "prague", "-sampleFailure", "offline"])
        try walk.arrive(walk.button(.retry))
        try audit(walk, .offline)
    }
}

/// By day, in Czech.
final class LightAudits: PageAudits {
    override var look: Look { .light }
}

/// At night, in English.
final class DarkAudits: PageAudits {
    override var look: Look { .dark }
}

/// In Czech and the largest text.
final class LargestTextAudits: PageAudits {
    override var look: Look { .largestText }
}
