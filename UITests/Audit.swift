import XCTest

extension XCTestCase {
    /// The system's accessibility audit of what is on the screen. What it finds fails the test, unless it is a
    /// wrong alarm, see `WrongAlarm`.
    @MainActor
    func audit(_ walk: Walk, _ page: AuditedPage) throws {
        let screenshot = walk.app.screenshot()
        attach(XCTAttachment(screenshot: screenshot), "PAGE \(page)")
        attach(XCTAttachment(string: walk.app.debugDescription), "TREE \(page)")
        let scene = try AuditedScene(page: page, walk: walk, picture: Picture(screenshot))
        var alarms = WrongAlarms()
        // The sizes of the text last: to try them the audit moves a scrolled page, and what it says of the
        // contrast after that belongs to other places than those it looks at.
        let kinds: [XCUIAccessibilityAuditType] = [
            [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait],
            [.dynamicType, .textClipped],
        ]
        for kind in kinds {
            try walk.app.performAccessibilityAudit(for: kind) { issue in
                let found = AuditedElement(issue)
                let reason = scene.measured(found) ?? alarms.reason(for: found, in: scene)
                print("AUDIT|\(self.name)|\(page)|\(found)|\(reason ?? "FAILS")")
                if reason == nil {
                    self.record(XCTIssue(type: .assertionFailure, compactDescription: "\(page): \(found)"))
                }
                // Dealt with, so that the audit goes on to the next.
                return true
            }
        }
    }

    @MainActor
    private func attach(_ attachment: XCTAttachment, _ name: String) {
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
