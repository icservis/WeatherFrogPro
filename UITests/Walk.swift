import XCTest

/// The app in one look, and the ways through its pages by the buttons a person has.
@MainActor
struct Walk {
    let look: Look
    let app: XCUIApplication

    init(_ look: Look, _ arguments: [String] = ["-sampleMood", "sun"]) {
        self.look = look
        app = XCUIApplication()
        // The simulator does not always take it the first time.
        for _ in 0..<5 where XCUIDevice.shared.appearance != look.appearance {
            XCUIDevice.shared.appearance = look.appearance
        }
        app.launchArguments = look.arguments + ["-ApplePersistenceIgnoreState", "YES"] + arguments
        app.launch()
    }

    // MARK: What is on the screen

    func button(_ word: Word) -> XCUIElement { app.buttons[word.text(look)].firstMatch }
    func words(_ word: Word) -> XCUIElement { app.staticTexts[word.text(look)].firstMatch }

    /// The first button whose words begin like this: a place tells its weather after its name.
    func button(from name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    /// The coming days, each a button that says whether it is open.
    func days(_ state: Word) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "value == %@", state.text(look)))
    }

    // MARK: Ways

    func openPlaces() throws {
        try tap(button(.places))
        try arrive(button(.settings))
    }

    func edit() throws {
        try openPlaces()
        try tap(button(.edit))
        try arrive(button(.done))
    }

    func search(_ text: String) throws {
        let field = app.textFields.firstMatch
        // On Places the field itself lies there, everywhere else a button leads to it.
        try tap(field.exists ? field : button(.find))
        try arrive(field)
        // It has the keyboard once the page has turned.
        try arrive(app.keyboards.firstMatch)
        field.typeText(text)
    }

    func openMap() throws {
        try openPlaces()
        try tap(button(.map))
        try arrive(button(.close))
        try arrive(button(.middleOfMap))
    }

    func openRoad() throws {
        try openPlaces()
        try tap(button(.road))
        try arrive(button(.close))
        try arrive(words(.roadTitle))
    }

    func openChart() throws {
        try tap(button(.chart))
        try arrive(button(.close))
    }

    func openSettings() throws {
        try openPlaces()
        try tap(button(.settings))
        try arrive(button(.close))
        try arrive(words(.settings))
    }

    func openAbout() throws {
        try openSettings()
        try scroll(to: button(.about))
        try tap(button(.about))
        try arrive(button(.back))
        try arrive(button(.licence))
    }

    func openLicence() throws {
        try openAbout()
        try tap(button(.licence))
        try arrive(words(.licence))
    }

    func openCredits() throws {
        try openAbout()
        try tap(button(.credits))
        try arrive(words(.credits))
    }

    func openWarnings() throws {
        try tap(button(from: Word.warning.text(look)))
        try arrive(button(.close))
    }

    func openDay() throws {
        app.swipeUp()
        let day = days(.collapsed).element(boundBy: 2)
        try scroll(to: day)
        try tap(day)
        try arrive(days(.expanded).firstMatch)
    }

    /// And waits until the window has the other shape.
    func turn(_ orientation: UIDeviceOrientation) throws {
        XCUIDevice.shared.orientation = orientation
        let end = Date.now.addingTimeInterval(15)
        while (app.frame.width > app.frame.height) != orientation.isLandscape {
            guard Date.now < end else { throw Lost(what: "the window did not turn") }
        }
    }

    // MARK: Waiting

    /// Waits until the element is there and stands still. Nothing here waits for a set time.
    func arrive(
        _ element: XCUIElement, timeout: TimeInterval = 15, file: StaticString = #filePath, line: UInt = #line
    ) throws {
        guard element.waitForExistence(timeout: timeout) else { throw Lost(what: "\(element) did not come") }
        let end = Date.now.addingTimeInterval(timeout)
        var last = CGRect.null
        var alike = 0
        while alike < 3 {
            guard Date.now < end else { throw Lost(what: "\(element) did not come to rest") }
            // Asking takes a moment, which is the pace of this.
            let frame = element.exists ? element.frame : .null
            alike = frame == last ? alike + 1 : 0
            last = frame
        }
    }

    func tap(_ element: XCUIElement) throws {
        try reach(element)
        element.tap()
    }

    /// Waits until a finger can reach it: a sheet or a chart that has just gone may still lie over it for a moment.
    func reach(_ element: XCUIElement) throws {
        try arrive(element)
        let isFree = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: element)
        guard XCTWaiter().wait(for: [isFree], timeout: 5) == .completed else {
            throw Lost(what: "\(element) cannot be tapped")
        }
    }

    /// With a finger that stays, as a slow hand does.
    func hold(_ element: XCUIElement, for seconds: TimeInterval = 0.4) throws {
        try arrive(element)
        element.press(forDuration: seconds)
    }

    func leave(_ element: XCUIElement) throws {
        guard element.waitForNonExistence(timeout: 15) else { throw Lost(what: "\(element) did not go") }
    }

    func scroll(to element: XCUIElement) throws {
        for _ in 0..<12 {
            if element.exists, element.isHittable { return }
            app.swipeUp()
        }
        throw Lost(what: "\(element) was not found by scrolling")
    }

    struct Lost: Error, CustomStringConvertible {
        let what: String
        var description: String { what }
    }
}
