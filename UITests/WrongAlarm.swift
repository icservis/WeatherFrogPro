import XCTest

/// A complaint of the audit that is wrong: its kind, where it comes, what exactly it is about, and why it is
/// no fault. A whole kind is never let through.
struct WrongAlarm: Sendable {
    let kind: XCUIAccessibilityAuditType
    /// `nil` for every page.
    var pages: Set<AuditedPage>?
    let because: String
    /// How many times on one page, for complaints that name no element.
    var unnamed = 0
    /// Which element is meant, for all others.
    var isMeant: @Sendable (AuditedElement, AuditedScene) -> Bool = { _, _ in false }

    /// Any of these words, in the language of the look.
    private static func words(_ words: Word...) -> @Sendable (AuditedElement, AuditedScene) -> Bool {
        { element, scene in words.contains { $0.text(scene.look) == element.label } }
    }

    static let all: [WrongAlarm] = contrast + hitRegion + description + elementDetection + textSize + clipped

    // MARK: Contrast, for what the picture does not clear already

    private static let contrast: [WrongAlarm] = [
        WrongAlarm(
            kind: .contrast, because: "It begins under the edge of the screen."
        ) { $0.frame.midY > $1.picture.size.height || $0.frame.midY < 0 },
        WrongAlarm(
            kind: .contrast, pages: AuditedPage.atRest.union(AuditedPage.scrolled),
            because: "A row that goes under the buttons at the foot fades there, and at rest it is not drawn at all."
        ) { $0.frame.maxY > $1.foot },
        WrongAlarm(
            kind: .contrast, pages: AuditedPage.scrolled,
            because: "What has run behind the pinned header. The high and low of the day fade in it."
        ) { $0.frame.minY < $1.frog.maxY },
        WrongAlarm(
            kind: .contrast, pages: AuditedPage.atRest,
            because: "The line for the word Tomorrow, kept free over the other parts of the day. It is empty."
        ) { element, _ in element.label.allSatisfy(\.isWhitespace) },
        WrongAlarm(
            kind: .contrast, pages: AuditedPage.overPlaces.union(AuditedPage.onTheRoad),
            because: "It lies on the low sheet of the places, which the raised sheet covers."
        ) { element, scene in
            words(.sampleNote, .find, .useLocation, .map, .onMap, .road)(element, scene)
                && element.frame.minY > scene.picture.size.height / 2
        },
        WrongAlarm(
            kind: .contrast, pages: [.chart, .chartLater],
            because: "It lies on Today, which the chart covers. VoiceOver does not find it there either.",
            isMeant: words(.sampleNote, .chart)),
        WrongAlarm(
            kind: .contrast, pages: AuditedPage.overPlaces, because: "What has run behind the title of the sheet."
        ) { $0.frame.minY < $1.title },
        WrongAlarm(
            kind: .contrast, pages: [.places, .edit], because: "The low sheet lies over this strip."
        ) { $0.frame.maxY > $1.lowSheet },
        WrongAlarm(
            kind: .contrast, pages: [.search], because: "A town that has run behind the edge of the sheet."
        ) { $0.frame.minY < $1.lowSheet + 40 && $0.frame.minX > 60 },
        WrongAlarm(
            kind: .contrast, pages: [.map],
            because: "It cannot be used before there is a pin. WCAG asks no contrast of such controls.",
            isMeant: words(.showWeather, .pin, .ownName)),
        WrongAlarm(
            kind: .contrast, pages: withMap, because: "Belongs to Apple's map.", isMeant: words(.mapLegal)),
        WrongAlarm(
            kind: .contrast, pages: [.drive, .driveUp],
            because: "An hour that is over. Nobody can leave then, and WCAG asks no contrast of what cannot be chosen."
        ) { element, scene in
            // The sunny sample begins before noon.
            isHour(element, scene) && Int(element.label).map { $0 < 12 } == true
        },
    ]

    // MARK: Size of what is touched

    private static let hitRegion: [WrongAlarm] = [
        WrongAlarm(
            kind: .hitRegion, pages: withMap, because: "Belongs to Apple's map.", isMeant: words(.mapLegal)),
        WrongAlarm(
            kind: .hitRegion, because: "Only the sample weather has this note, and it is no control.",
            isMeant: words(.sampleNote)),
        WrongAlarm(
            kind: .hitRegion, pages: [.severe], because: "A note for VoiceOver over the hours, no control.",
            isMeant: words(.localTime)),
    ]

    // MARK: Elements without words

    private static let description: [WrongAlarm] = [
        WrongAlarm(
            kind: .sufficientElementDescription, pages: [.search],
            because: "The three words that the system's keyboard proposes, while it has none."
        ) { $0.type == .button && $0.label.isEmpty && $0.frame.maxY == $1.keyboard.minY },
    ]

    // MARK: Words that no element has

    private static let elementDetection: [WrongAlarm] = [
        WrongAlarm(
            kind: .elementDetection, pages: [.clearNight],
            because: "The name of the next day over its first hour, which says it with its own words.", unnamed: 1),
        WrongAlarm(
            kind: .elementDetection, pages: [.sun, .days],
            because: "Hours of the largest text that are half behind something. Each row on the picture has its "
                + "element.",
            unnamed: 3),
        WrongAlarm(
            kind: .elementDetection, pages: AuditedPage.overPlaces.union(AuditedPage.onTheRoad),
            because: "The words of the page below, which is hidden while a sheet lies over it.", unnamed: 3),
    ]

    // MARK: Text that does not grow all the way

    private static let textSize: [WrongAlarm] = [
        WrongAlarm(
            kind: .dynamicType, because: "Only the sample weather has this note.", isMeant: words(.sampleNote)),
        WrongAlarm(
            kind: .dynamicType, pages: [.places, .edit, .search],
            because: "It would run into the title. A finger that stays on it shows it large.",
            isMeant: words(.edit, .done)),
        WrongAlarm(
            kind: .dynamicType, pages: AuditedPage.atRest.union(AuditedPage.scrolled).union(AuditedPage.withoutWeather),
            because: "The header stops at the second of the five largest sizes, 1.8 times the usual one, so that the "
                + "number and the first rows stay on the screen.",
            isMeant: isHeader),
        WrongAlarm(
            kind: .dynamicType,
            pages: AuditedPage.overPlaces.union(AuditedPage.onTheRoad).union([.places, .edit, .search]),
            because: "The three ways on the low sheet stop at 1.8 times their size, so that places stay in sight.",
            isMeant: words(.useLocation, .map, .onMap, .road)),
        WrongAlarm(
            kind: .dynamicType, pages: [.map, .mapPin],
            because: "The name and the degrees at a pin stop at 1.6 times their size, or they would cover the map."
        ) { element, _ in ["Praha", "Prague", "Oslo", "21°", "4°"].contains(element.label) },
        WrongAlarm(
            kind: .dynamicType, pages: [.drive, .driveUp],
            because: "What lies on the map stops at 1.4 times its size and the name over it at 1.8 times, or they "
                + "would cover the road. The sheet says each stop in any size, and a finger that stays shows the name "
                + "large."
        ) { $0.type == .staticText && $0.frame.minY < $1.driveSheet },
        WrongAlarm(
            kind: .dynamicType, pages: [.driveUp],
            because: "The words along the line stop at 1.2 times their size, side by side in a height that stays. What "
                + "is read of them stands over it in any size."
        ) { $0.type == .staticText && $1.driveSheet + 220 < $0.frame.minY && $0.frame.height < 20 },
        WrongAlarm(
            kind: .dynamicType, pages: [.drive, .driveUp],
            because: "Nine hours stand beside each other under the slider. The time that is chosen stands over them.",
            isMeant: isHour),
        WrongAlarm(
            kind: .dynamicType, pages: [.drive, .driveUp],
            because: "Leaving and arriving go under each other when the text grows, to three times their size."
        ) { $0.type == .staticText && abs($0.frame.midY - $1.leaving.midY) < 2 },
        WrongAlarm(
            kind: .dynamicType,
            because: "They grow to three times their size, measured in the largest text.",
            isMeant: words(
                .pinned, .mark, .sources, .feelsLike, .pressure, .humidity, .uvIndex, .visibility, .dewPoint)),
    ]

    // MARK: Text that is cut off

    private static let clipped: [WrongAlarm] = [
        WrongAlarm(
            kind: .textClipped, pages: AuditedPage.atRest.union(AuditedPage.scrolled),
            because: "The header takes more lines when the text grows. It is whole in every size.", unnamed: 2,
            isMeant: isHeader),
        WrongAlarm(
            kind: .textClipped, pages: [.day],
            because: "The rows of an open day take more lines when the text grows.", unnamed: 1),
        WrongAlarm(
            kind: .textClipped, pages: [.settingsFoot],
            because: "The units stand in rows and no more in columns when the text grows.", unnamed: 2),
        WrongAlarm(
            kind: .textClipped,
            pages: AuditedPage.overPlaces.union(AuditedPage.onTheRoad).union([.places, .edit, .search]),
            because: "The location takes more lines, and the pictures a row each when their words do not fit.",
            isMeant: words(.useLocation, .map, .onMap, .road)),
        WrongAlarm(
            kind: .textClipped, because: "The link goes under the mark when it does not fit beside it.",
            isMeant: words(.sources)),
        WrongAlarm(
            kind: .textClipped, pages: [.map, .mapPin],
            because: "The prompt of the field for a name gets smaller where it does not fit, and stays whole."
        ) { element, _ in element.type == .textField },
        WrongAlarm(
            kind: .textClipped, pages: [.warnings], because: "The title of a warning takes the lines it needs."
        ) { element, _ in element.label.contains("Sample: ") },
    ]

    private static let withMap = AuditedPage.onTheRoad.union([.map, .mapPin])

    /// Under the slider for the time of leaving.
    @Sendable private static func isHour(_ element: AuditedElement, _ scene: AuditedScene) -> Bool {
        Int(element.label) != nil && element.frame.minY > scene.picture.size.height * 0.8
    }

    /// The words over the frog: the place, its weather and the sentences.
    @Sendable private static func isHeader(_ element: AuditedElement, _ scene: AuditedScene) -> Bool {
        element.type == .staticText && element.frame.minX == 20 && element.frame.maxY < scene.frog.maxY
    }
}

/// The wrong alarms of one audit, each of which may come only as often as it says.
struct WrongAlarms {
    private var unnamed = WrongAlarm.all.map(\.unnamed)

    mutating func reason(for element: AuditedElement, in scene: AuditedScene) -> String? {
        for (index, alarm) in WrongAlarm.all.enumerated()
        where alarm.kind == element.kind && alarm.pages?.contains(scene.page) != false {
            if element.isNamed {
                if alarm.isMeant(element, scene) { return alarm.because }
            } else if unnamed[index] > 0 {
                unnamed[index] -= 1
                return alarm.because
            }
        }
        return nil
    }
}
