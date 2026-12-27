import XCTest

/// What an audit cannot see: every page can be left again, and the frog is on the screen once.
@MainActor
final class WalkTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testChart() throws {
        let walk = Walk(.light)
        try isOnToday(walk)
        try walk.openChart()
        try hasOneFrog(walk, "chart")
        // The hours fill the page. For VoiceOver's finger they leave out the name over them and the foot.
        let hours = walk.app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Příštích'")).firstMatch
        try walk.arrive(hours)
        for other in [walk.app.staticTexts["Praha"], walk.app.links[Word.sources.text(walk.look)]] {
            XCTAssertFalse(hours.frame.intersects(other.firstMatch.frame), "\(other)")
        }
        // He goes out of sight with the first hours.
        walk.app.swipeLeft()
        try walk.tap(walk.button(.now))
        try walk.leave(walk.button(.now))
        try hasOneFrog(walk, "chart at now again")
        try walk.tap(walk.button(.close))
        try isOnToday(walk)
    }

    func testOpenedDay() throws {
        let walk = Walk(.light)
        try walk.openDay()
        try hasOneFrog(walk, "day")
        let open = walk.days(.expanded).firstMatch
        try walk.tap(open)
        try walk.leave(open)
        try hasOneFrog(walk, "day closed")
    }

    func testPlacesAndEdit() throws {
        let walk = Walk(.light)
        try walk.edit()
        try hasOneFrog(walk, "edit")
        try walk.tap(walk.button(.done))
        try isOnPlaces(walk)
        // Each place leads to its page, and there is a way back to the list.
        for place in ["Oslo", "Praha"] {
            try walk.tap(walk.button(from: place))
            try isOnToday(walk)
            try walk.arrive(walk.app.staticTexts[place].firstMatch)
            try walk.openPlaces()
            try isOnPlaces(walk)
        }
    }

    func testSearch() throws {
        let walk = Walk(.light)
        // Left again it leads back to the page it was started from.
        try walk.search("Spring")
        try hasOneFrog(walk, "search")
        try leaveSearch(walk)
        try isOnToday(walk)
        try walk.openPlaces()
        try walk.search("Spring")
        try walk.arrive(walk.button(from: "Spring"))
        // The places lie under the towns then, and VoiceOver finds a way out in their place.
        XCTAssertFalse(walk.button(from: "Oslo").exists)
        XCTAssertTrue(walk.button(.close).exists)
        try leaveSearch(walk)
        try isOnPlaces(walk)
        XCTAssertFalse(walk.button(.close).exists)
        // And by the town that was looked for.
        try walk.search("Vsetin")
        try walk.tap(walk.button(from: "Vsetín"))
        try isOnToday(walk)
        try walk.arrive(walk.app.staticTexts["Vsetín"].firstMatch)
    }

    /// By a tap beside the towns, between the title and the buttons.
    private func leaveSearch(_ walk: Walk) throws {
        let title = walk.words(.places)
        title.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: 60, dy: 0)).tap()
        try walk.leave(walk.app.keyboards.firstMatch)
    }

    func testMap() throws {
        let walk = Walk(.light)
        try walk.openMap()
        try hasOneFrog(walk, "map")
        try walk.tap(walk.button(.close))
        try isOnPlaces(walk)
        try walk.tap(walk.button(.map))
        try walk.tap(walk.button(.middleOfMap))
        try walk.tap(walk.button(.showWeather))
        try isOnToday(walk)
    }

    func testWarnings() throws {
        let walk = Walk(.light, ["-sampleMood", "rain", "-sampleWarnings", "3"])
        try walk.openWarnings()
        try hasOneFrog(walk, "warnings")
        // Each of the three keeps its way to the agency.
        XCTAssertEqual(walk.app.links.matching(identifier: Word.warningDetails.text(walk.look)).count, 3)
        try walk.tap(walk.button(.close))
        try isOnToday(walk)
    }

    func testSettings() throws {
        let walk = Walk(.light)
        try walk.openAbout()
        try hasOneFrog(walk, "about")
        for page in [Word.licence, .credits] {
            try walk.tap(walk.button(page))
            try walk.arrive(walk.words(page))
            try hasOneFrog(walk, page.text(walk.look))
            try walk.tap(walk.button(.back))
            try walk.arrive(walk.button(page))
        }
        try walk.tap(walk.button(.back))
        try walk.arrive(walk.words(.settings))
        try hasOneFrog(walk, "settings")
        try walk.tap(walk.button(.close))
        try isOnPlaces(walk)
    }

    func testFirstStart() throws {
        let walk = Walk(.light, ["-samplePlaces", "none"])
        try walk.arrive(walk.words(.welcome))
        try hasOneFrog(walk, "first start")
        try walk.tap(walk.button(.settings))
        try walk.arrive(walk.words(.settings))
        try hasOneFrog(walk, "settings at first start")
        try walk.tap(walk.button(.close))
        try walk.leave(walk.button(.close))
        try walk.search("Praha")
        try walk.tap(walk.button(from: "Praha"))
        try isOnToday(walk)
    }

    /// Without weather the page still leads to the other places.
    func testLoadingAndNoInternet() throws {
        for arguments in [["-sampleDelay", "600"], ["-sampleFailure", "offline"]] {
            let walk = Walk(.light, ["-place", "prague"] + arguments)
            try walk.arrive(walk.words(arguments[0] == "-sampleDelay" ? .loading : .offline))
            try hasOneFrog(walk, arguments[1])
            try walk.openPlaces()
            try isOnPlaces(walk)
        }
    }

    // MARK: Where the walk is

    private func isOnToday(_ walk: Walk) throws {
        try walk.leave(walk.button(.close))
        try walk.leave(walk.button(.edit))
        try walk.reach(walk.button(.places))
        try hasOneFrog(walk, "today")
    }

    private func isOnPlaces(_ walk: Walk) throws {
        try walk.leave(walk.button(.close))
        try walk.reach(walk.button(.edit))
        try hasOneFrog(walk, "places")
    }

    /// Looks again for a while, because he may still be on his way.
    private func hasOneFrog(_ walk: Walk, _ page: String) throws {
        var picture = walk.app.screenshot()
        let end = Date.now.addingTimeInterval(5)
        var count = try Frogs.count(in: Picture(picture))
        while count != 1, Date.now < end {
            picture = walk.app.screenshot()
            count = try Frogs.count(in: Picture(picture))
        }
        guard count != 1 else { return }
        let attachment = XCTAttachment(screenshot: picture)
        attachment.name = "FROGS \(page)"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTFail("\(count) frogs on the page \(page)")
    }
}
