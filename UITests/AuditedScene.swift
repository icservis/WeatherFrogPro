import XCTest

/// The pages the audit looks at, some of them twice.
enum AuditedPage: String, CustomStringConvertible {
    case sun = "today-sun", heat = "today-heat", clearNight = "today-clearNight"
    case rain = "today-rain", frost = "today-frost", severe = "today-severe"
    /// Today scrolled to its days, to its end, and with a day open.
    case days = "today-days", foot = "today-foot", day
    case chart, chartLater = "chart-later"
    case places, edit, search
    case map, mapPin = "map-pin", warnings, settings, settingsFoot = "settings-foot", about, licence, credits
    case road, drive, driveUp = "drive-up"
    case start, loading, offline

    var description: String { rawValue }

    static let atRest: Set = [sun, heat, clearNight, rain, frost, severe]
    static let scrolled: Set = [days, foot, day]
    /// Sheets that lie over the places.
    static let overPlaces: Set = [map, mapPin, settings, settingsFoot, about, licence, credits]
    /// The weather on the road, over the places too, with a map of its own.
    static let onTheRoad: Set = [road, drive, driveUp]
    static let withoutWeather: Set = [start, loading, offline]
}

/// What the audit complains about. It does not always say which element it means.
struct AuditedElement: CustomStringConvertible {
    let kind: XCUIAccessibilityAuditType
    let complaint: String
    let type: XCUIElement.ElementType?
    let label: String
    let frame: CGRect

    @MainActor
    init(_ issue: XCUIAccessibilityAuditIssue) {
        kind = issue.auditType
        complaint = issue.compactDescription
        type = issue.element?.elementType
        label = issue.element?.label ?? ""
        frame = issue.element?.frame ?? .null
    }

    var isNamed: Bool { type != nil }

    var description: String {
        guard let type else { return "\(complaint)|unnamed" }
        let sides = [frame.minX, frame.minY, frame.width, frame.height].map { "\(Int($0.rounded()))" }
        return "\(complaint)|\(type.rawValue)|\(label)|\(sides.joined(separator: " "))"
    }
}

/// The page while it is audited, with what the wrong alarms are told by.
struct AuditedScene {
    let page: AuditedPage
    let look: Look
    let picture: Picture
    /// He holds the edge of the top sheet, so that the header of the page ends at his chin.
    let frog: CGRect
    /// The upper edge of the buttons at the foot of Today, with the note of the sample over them.
    let foot: CGFloat
    /// The lower edge of the round button beside the title of a sheet.
    let title: CGFloat
    /// The upper edge of the low sheet of the places.
    let lowSheet: CGFloat
    /// The upper edge of the sheet that shows a drive.
    let driveSheet: CGFloat
    /// The button with the time of leaving, on that sheet.
    let leaving: CGRect
    let keyboard: CGRect

    @MainActor
    init(page: AuditedPage, walk: Walk, picture: Picture) {
        self.page = page
        self.picture = picture
        look = walk.look
        func frame(_ element: XCUIElement) -> CGRect? { element.exists ? element.frame : nil }
        frog = frame(walk.button(.frog)) ?? .null
        title = frame(walk.button(.close))?.maxY ?? 0
        // Rows fade in the last points above.
        foot = (frame(walk.button(.places))?.minY ?? picture.size.height) - 60
        lowSheet = (frame(walk.words(.sampleNote))?.minY ?? picture.size.height) - 20
        // Apple's mark stands right over it.
        driveSheet = frame(walk.app.links[Word.mapLegal.text(walk.look)].firstMatch)?.maxY ?? 0
        leaving = frame(walk.button(.dayOfLeaving)) ?? .null
        keyboard = frame(walk.app.keyboards.firstMatch) ?? .null
    }

    /// The audit guesses the colours of a text, and over a sky, a gradient or glass it guesses wrong. Where the
    /// picture itself shows enough contrast, there is no fault.
    func measured(_ element: AuditedElement) -> String? {
        guard element.kind == .contrast, element.isNamed, let contrast = picture.contrast(in: element.frame),
            contrast >= 4.5
        else { return nil }
        return "measured \(contrast.formatted(.number.precision(.fractionLength(1)))) to 1"
    }
}
