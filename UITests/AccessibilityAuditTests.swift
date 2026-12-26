import XCTest

/// The system's accessibility audit on each main screen, with made-up weather.
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    private static let weather = [
        "-samplePlaces", "few", "-place", "prague", "-sampleNow", "2026-12-25T07:30:00Z",
    ]

    override func setUp() {
        continueAfterFailure = true
    }

    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        // Czech, whose words are the longer ones.
        app.launchArguments = [
            "-AppleLanguages", "(cs)", "-AppleLocale", "cs_CZ", "-ApplePersistenceIgnoreState", "YES",
        ] + arguments
        app.launch()
        return app
    }

    private func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit { issue in
            let reason = self.exclusion(issue, in: app)
            if reason == nil {
                print("AUDIT \(self.name): \(issue.compactDescription) | \(issue.element?.debugDescription ?? "no element")")
            }
            return reason != nil
        }
    }

    /// Why a finding is left as it is, or `nil` for one that fails the test.
    private func exclusion(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication) -> String? {
        let element = issue.element
        let label = element?.label ?? ""
        let frame = element?.frame ?? .zero
        let isBarButton = element?.elementType == .button && app.navigationBars.buttons[label].exists
        switch issue.auditType {
        case .dynamicType:
            if isBarButton { return "The system's bar buttons do not grow." }
            if name.contains("testChart") { return "The chart stops at xxxLarge, or no room is left for the curve." }
            if label == "Ukázka, ne skutečné počasí" { return "The sign of test builds stops at xxxLarge." }
            // The screenshots show them grow. At large text the pickers change style, which rebuilds the rows.
            if name.contains("testSettings") { return "Rebuilt rows read as not growing." }
        case .textClipped:
            // The audit measures the spoken words against the frame of the short written ones.
            if element == nil && name.contains("testTenDays") { return "A row of the ten days speaks a sentence." }
            if label.contains("stupňů Celsia") { return "Written as 8°, spoken in words." }
        case .contrast:
            if isBarButton { return "A system bar button on glass." }
            if frame.maxY > app.windows.firstMatch.frame.maxY - 60 { return "Under the system's fade at the foot of the screen." }
        case .sufficientElementDescription:
            let keyboard = app.keyboards.firstMatch
            if keyboard.exists && frame.minY >= keyboard.frame.minY - 60 { return "The system's keyboard." }
        default:
            break
        }
        return nil
    }

    func testForecast() throws {
        try audit(launch(Self.weather))
    }

    func testPlaces() throws {
        let app = launch(Self.weather)
        app.buttons["Místa"].tap()
        XCTAssert(app.staticTexts["Moje poloha"].waitForExistence(timeout: 5))
        try audit(app)
    }

    func testFindTown() throws {
        let app = launch(Self.weather)
        app.buttons["Najít město"].firstMatch.tap()
        app.textFields.firstMatch.typeText("Spring")
        try audit(app)
    }

    func testTenDays() throws {
        let app = launch(Self.weather)
        app.swipeUp()
        // Tomorrow opens its details in the page.
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'sobota'")).firstMatch.tap()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'prosince'")).firstMatch
            .waitForExistence(timeout: 5))
        try audit(app)
    }

    func testChart() throws {
        let app = launch(Self.weather)
        app.buttons["Graf"].tap()
        XCTAssert(app.buttons["Zavřít"].waitForExistence(timeout: 5))
        try audit(app)
    }

    func testWelcome() throws {
        try audit(launch(["-samplePlaces", "none"]))
    }

    func testSettings() throws {
        try audit(launch(Self.weather + ["-showPage", "settings"]))
    }

    func testAbout() throws {
        try audit(launch(Self.weather + ["-showPage", "about"]))
    }

    func testLicence() throws {
        try audit(launch(Self.weather + ["-showPage", "licence"]))
    }

    func testCredits() throws {
        try audit(launch(Self.weather + ["-showPage", "credits"]))
    }

    func testError() throws {
        try audit(launch(Self.weather + ["-sampleFailure", "offline"]))
    }
}
