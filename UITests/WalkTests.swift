import XCTest

/// What an audit cannot see: every page can be left again, and the frog is on the screen once.
@MainActor
final class WalkTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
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
        // He stays where he is while the hours move.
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

    /// Its weather runs out under the open chart. What comes later is shown on Today.
    func testTheChartDoesNotOpenByItself() throws {
        let walk = Walk(.light, ["-place", "prague", "-sampleLifetime", "40"])
        try walk.openChart()
        try walk.arrive(walk.button(.retry), timeout: 60)
        try walk.tap(walk.button(.retry))
        try walk.leave(walk.button(.retry))
        try walk.arrive(walk.app.links[Word.sources.text(walk.look)].firstMatch)
        try isOnToday(walk)
    }

    /// The button on the list brings back the place that is open, and leaves the page with it.
    func testRemovedPlaceComesBack() throws {
        let walk = Walk(.light)
        try walk.openPlaces()
        try walk.tap(walk.button(from: "Oslo"))
        try isOnToday(walk)
        try walk.edit()
        let minus = walk.button(from: "\(Word.remove.text(walk.look)): Oslo")
        try walk.tap(minus)
        try walk.leave(minus)
        try walk.tap(walk.button(.undo))
        try walk.arrive(minus)
        XCTAssertFalse(walk.button(.undo).exists)
        // Without a tap it goes by itself, and the place stays away.
        try walk.tap(minus)
        try walk.arrive(walk.button(.undo))
        try walk.leave(walk.button(.undo))
        XCTAssertFalse(minus.exists)
        try walk.tap(walk.button(.done))
        try walk.tap(walk.button(from: "Praha"))
        try isOnToday(walk)
    }

    /// With its only place gone the list stays while it offers the way back, and then the app begins anew.
    func testTheOnlyPlaceComesBack() throws {
        let walk = Walk(.light, ["-samplePlaces", "none"])
        try walk.arrive(walk.words(.welcome))
        try walk.search("Praha")
        try walk.tap(walk.button(from: "Praha"))
        try isOnToday(walk)
        try walk.openPlaces()
        let place = walk.button(from: "Praha")
        for brings in [true, false] {
            try walk.hold(place, for: 1.2)
            try walk.tap(walk.button(.remove))
            try walk.arrive(walk.button(.undo))
            try hasOneFrog(walk, "list without a place")
            if brings {
                try walk.tap(walk.button(.undo))
                try walk.reach(place)
                try walk.leave(walk.button(.undo))
                try hasOneFrog(walk, "list with its place again")
            }
        }
        try walk.arrive(walk.words(.welcome))
        XCTAssertFalse(walk.button(.undo).exists)
        try hasOneFrog(walk, "start without a place")
    }

    /// The second of two quick taps presses nothing that a page brings under the finger. These two are so quick that it
    /// comes before the page: that a page on its way takes none either is held by `Shield` and its tests.
    func testDoubleTaps() throws {
        for word in [Word.places, .chart, .find] {
            let walk = Walk(.light)
            try walk.reach(walk.button(word))
            walk.button(word).doubleTap()
            switch word {
            case .chart: try walk.reach(walk.button(.close))
            case .find: try walk.arrive(walk.app.keyboards.firstMatch)
            default:
                try isOnPlaces(walk)
                XCTAssertTrue(walk.button(.useLocation).isEnabled)
                for (word, title) in [(Word.settings, Word.settings), (.map, .map)] {
                    walk.button(word).doubleTap()
                    try walk.arrive(walk.words(title))
                    try walk.reach(walk.button(.close))
                    if word == .map { XCTAssertFalse(walk.button(.showWeather).isEnabled) }
                    walk.button(.close).doubleTap()
                    try isOnPlaces(walk)
                }
            }
        }
    }

    // MARK: Turned on its side

    func testTurnedWithTheList() throws {
        let walk = Walk(.light)
        try walk.openPlaces()
        try walk.turn(.landscapeLeft)
        // The chart stands beside it.
        try walk.reach(walk.button(.hidePlaces))
        try hasOneFrog(walk, "list on its side")
        try walk.turn(.portrait)
        try isOnPlaces(walk)
        try walk.turn(.landscapeLeft)
        try walk.tap(walk.button(from: "Oslo"))
        try walk.leave(walk.button(.hidePlaces))
        try walk.arrive(walk.app.staticTexts["Oslo"].firstMatch)
        try hasOneFrog(walk, "chart on its side")
        try walk.turn(.portrait)
        try isOnToday(walk)
    }

    func testTurnedDuringASearch() throws {
        let walk = Walk(.light)
        try walk.search("Vsetin")
        try walk.turn(.landscapeLeft)
        try walk.arrive(walk.app.keyboards.firstMatch)
        XCTAssertEqual(walk.app.textFields.firstMatch.value as? String, "Vsetin")
        try walk.reach(walk.button(from: "Vsetín"))
        try walk.turn(.portrait)
        XCTAssertEqual(walk.app.textFields.firstMatch.value as? String, "Vsetin")
        try walk.tap(walk.button(from: "Vsetín"))
        try isOnToday(walk)
    }

    func testTurnedWithANewName() throws {
        // Among twenty there is a pin.
        let walk = Walk(.light, ["-samplePlaces", "twenty"])
        try walk.openPlaces()
        try walk.hold(walk.button(from: "Cottage"), for: 1.2)
        try walk.tap(walk.button(.rename))
        try walk.arrive(walk.app.keyboards.firstMatch)
        let field = walk.app.textFields.firstMatch
        field.typeText("Xy")
        try walk.turn(.landscapeLeft)
        try walk.reach(walk.button(.rename))
        XCTAssertEqual(field.value as? String, "CottageXy")
        // Nothing of the list lies over it.
        try walk.arrive(walk.app.keyboards.firstMatch)
        XCTAssertFalse(walk.button(.find).exists && walk.button(.find).isHittable)
        XCTAssertLessThan(walk.button(.rename).frame.maxY, walk.app.keyboards.firstMatch.frame.minY)
        field.typeText("Qq")
        try walk.turn(.portrait)
        try walk.reach(walk.button(.rename))
        XCTAssertEqual(field.value as? String, "CottageXyQq")
        try walk.tap(walk.button(.rename))
        try walk.reach(walk.button(from: "CottageXyQq"))
    }

    func testTurnedWithTheMap() throws {
        let walk = Walk(.light)
        try walk.openMap()
        try walk.tap(walk.button(.middleOfMap))
        try walk.turn(.landscapeLeft)
        // It still has its pin.
        try walk.reach(walk.button(.showWeather))
        XCTAssertTrue(walk.button(.showWeather).isEnabled)
        try walk.arrive(walk.app.links[Word.mapLegal.text(walk.look)].firstMatch)
        try hasOneFrog(walk, "map on its side")
        // A finger that moves the map from the window's edge does not pull the list in.
        let window = walk.app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.6))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6)))
        XCTAssertFalse(walk.button(.hidePlaces).waitForExistence(timeout: 1))
        try walk.turn(.portrait)
        try walk.reach(walk.button(.showWeather))
        XCTAssertTrue(walk.button(.showWeather).isEnabled)
        try walk.tap(walk.button(.close))
        try isOnPlaces(walk)
    }

    func testTurnedWithoutAPlace() throws {
        let walk = Walk(.light, ["-samplePlaces", "none"])
        try walk.arrive(walk.words(.welcome))
        try walk.turn(.landscapeLeft)
        try walk.arrive(walk.words(.welcome))
        for way in [Word.find, .useLocation, .map] { try walk.reach(walk.button(way)) }
        try hasOneFrog(walk, "first start on its side")
        // The settings are in the list there.
        try walk.tap(walk.button(.places))
        try walk.tap(walk.button(.settings))
        try walk.arrive(walk.words(.settings))
        try walk.turn(.portrait)
        try walk.arrive(walk.words(.settings))
        try walk.tap(walk.button(.close))
        try walk.arrive(walk.words(.welcome))
        try walk.turn(.landscapeLeft)
        try walk.search("Praha")
        try walk.tap(walk.button(from: "Praha"))
        try walk.leave(walk.words(.welcome))
        try walk.arrive(walk.app.staticTexts["Praha"].firstMatch)
        try hasOneFrog(walk, "chart of the first place")
    }

    func testTurnedOffline() throws {
        let walk = Walk(.light, ["-place", "prague", "-sampleFailure", "offline"])
        try walk.arrive(walk.words(.offline))
        try walk.turn(.landscapeLeft)
        try walk.arrive(walk.words(.offline))
        try walk.reach(walk.button(.retry))
        try hasOneFrog(walk, "offline on its side")
        try walk.tap(walk.button(.places))
        try walk.reach(walk.button(from: "Oslo"))
        try hasOneFrog(walk, "list offline on its side")
        try walk.tap(walk.button(.hidePlaces))
        try walk.turn(.portrait)
        try walk.arrive(walk.words(.offline))
        try hasOneFrog(walk, "offline")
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
        // That of the app is turned the wrong way while the phone lies on its side.
        var picture = XCUIScreen.main.screenshot()
        let end = Date.now.addingTimeInterval(5)
        var count = try Frogs.count(in: Picture(picture))
        while count != 1, Date.now < end {
            picture = XCUIScreen.main.screenshot()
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
