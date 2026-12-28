import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

/// The three sizes of the drawing first: phone, Mac, small phone. Then the others of Apple's table (Human Interface
/// Guidelines, Widgets), down to an iPad mini and a small phone with a zoomed screen. The Mac's are not in it.
private enum Sizes {
    static let small = [170, 164, 155, 158, 150, 148, 146, 141].map { CGSize(width: $0, height: $0) }
    static let medium = [
        (364, 170), (344, 164), (329, 155), (378.5, 170), (360, 169), (348, 157), (338, 158), (342, 155), (327.5, 150),
        (321, 148), (320.5, 146), (305.5, 141), (292, 141),
    ].map { CGSize(width: $0.0, height: $0.1) }
    static let large = [
        (364, 382), (344, 344), (329, 345), (378.5, 378.5), (342, 342), (327.5, 327.5), (321, 324), (320.5, 320.5),
        (305.5, 305.5), (292, 311),
    ].map { CGSize(width: $0.0, height: $0.1) }
    static let rectangular = [
        (172, 76), (153, 68), (160, 72), (157, 72), (162, 72),
        // What an iPhone 18 Pro gives of its 162 x 72, on the Lock Screen and in the system's widget list.
        (148, 58),
        // All of them without a margin of 8, a point more than measured there.
        (156, 60), (137, 52), (144, 56), (141, 56), (146, 56),
    ].map { CGSize(width: $0.0, height: $0.1) }

    static func of(_ family: WidgetLine.Family) -> [CGSize] {
        switch family {
        case .small: small
        case .medium: medium
        case .large: large
        case .rectangular: rectangular
        }
    }
}

private let languages = ["en_GB", "cs_CZ", "en_US"]
private let typeSizes: [DynamicTypeSize] = [
    .small, .large, .xxxLarge, .accessibility1, .accessibility3, .accessibility5,
]

/// - Parameter made: the time in Prague at which an old forecast was made that is still shown, such as 23.4 for 23:24.
private func content(
    _ mood: SampleMood, locale: String = "en_GB", hasWarning: Bool = false, source: WidgetContent.Source = .service,
    made: Double? = nil
) throws -> WidgetContent {
    let zone = try #require(TimeZone(identifier: "Europe/Prague"))
    let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
    let forecast = Forecast.sample(mood, at: coordinate, date: mood.moment, timeZone: zone)
    var content = WidgetContent(
        place: Place(kind: .pin(id: UUID(), name: "Praha", near: nil), coordinate: coordinate), forecast: forecast,
        at: mood.moment,
        madeAt: made.map { Calendar(identifier: .gregorian).startOfDay(for: mood.moment, in: zone) + $0 * 3600 },
        timeZone: zone, source: source, format: WeatherFormat(locale: Locale(identifier: locale)))
    if !hasWarning { content.warning = nil }
    return content
}

private extension Calendar {
    func startOfDay(for date: Date, in zone: TimeZone) -> Date {
        var calendar = self
        calendar.timeZone = zone
        return calendar.startOfDay(for: date)
    }
}

/// 100 letters each, as long as the longest titles of real warnings.
private let longTitles = [
    "Ukázková výstraha: velmi silné bouřky s přívalovým deštěm, krupobitím a nárazy větru přes 90 km/h zde",
    "Vzorová výstraha na nebezpečné nahromadění nejnepříznivějších povětrnostních jevů a rozvodnění potoků",
    "Sample warning: heavy rain may flood streets, cellars and underpasses, and streams may rise in minute",
].map { String($0.prefix(100)) }

private func long(_ title: String, source: WidgetContent.Source = .service) throws -> WidgetContent {
    var content = try content(.rain, locale: "cs_CZ", source: source)
    content.warning = WidgetContent.Warning(
        title: title, severity: "Závažnost: extrémní", agency: "Ukázková meteorologická služba")
    return content
}

/// All words of a plan in one row, however they were broken.
private func words(_ plan: WidgetPlan) -> String {
    plan.lines.map(\.text).joined(separator: " ").replacing("\u{a0}", with: " ")
}

/// Without any space, because a long word may have been broken as well.
private func letters(_ text: String) -> String { text.filter { !$0.isWhitespace } }

/// Whether title, severity and agency all stand there as they came.
private func isQuoted(_ warning: WidgetContent.Warning, in plan: WidgetPlan) -> Bool {
    letters(plan.lines.filter { $0.ink == .onWarning }.map(\.text).joined())
        .contains(letters(warning.title + warning.severity + warning.agency))
}

struct WidgetPlanTests {
    @Test(arguments: WidgetLine.Family.allCases, SampleMood.allCases)
    func nothingLeavesTheWidgetAndNoWordsTouch(_ family: WidgetLine.Family, mood: SampleMood) throws {
        for locale in ["en_US", "cs_CZ"] {
            for hasWarning in [false, true] {
                let content = try content(mood, locale: locale, hasWarning: hasWarning)
                guard hasWarning == (content.warning != nil) else { continue }
                for typeSize in [DynamicTypeSize.large, .xxxLarge, .accessibility5] {
                    // The middle text size only at the drawn sizes, to save time.
                    let isDrawnOnly = typeSize == .xxxLarge && family != .rectangular
                    for size in isDrawnOnly ? Array(Sizes.of(family).prefix(3)) : Sizes.of(family) {
                        for isFlat in family == .rectangular ? [true] : typeSize == .large ? [false, true] : [false] {
                            check(family, .init(
                                content: content, size: size, isFlat: isFlat, typeSize: typeSize))
                        }
                    }
                }
            }
        }
    }

    /// Collects what is wrong, because one expectation for each pair of words takes minutes.
    private func check(_ family: WidgetLine.Family, _ request: WidgetPlan.Request) {
        let plan = WidgetPlan(for: family, request)
        let whole = CGRect(origin: .zero, size: request.size).insetBy(dx: -0.75, dy: -1.5)
        let lines = plan.lines + (plan.hours?.lines ?? []) + (plan.days?.lines ?? [])
        let note = "\(request.typeSize) \(request.size) flat \(request.isFlat)"
        var problems: [String] = []
        for (index, line) in lines.enumerated() {
            if !whole.contains(line.frame) { problems.append("\(line.text) leaves the widget: \(line.frame)") }
            if line.type.size < WidgetType.smallest { problems.append("\(line.text) is too small") }
            for other in lines[(index + 1)...] {
                // Lines have air of their own above and below the letters.
                let touch = line.frame.insetBy(dx: 0.5, dy: 2).intersects(other.frame.insetBy(dx: 0.5, dy: 2))
                if touch { problems.append("\(line.text) touches \(other.text)") }
            }
        }
        if plan.mark == nil { problems.append("no mark") }
        #expect(problems.isEmpty, "\(note)")
    }

    /// Where they meet, he hides at most the agreed share. In one colour he does not touch the number.
    @Test(arguments: WidgetLine.Family.allCases, SampleMood.allCases)
    func theFrogLeavesTheNumberReadable(_ family: WidgetLine.Family, mood: SampleMood) throws {
        for size in Sizes.of(family) {
            for isFlat in [false, true] where isFlat || family != .rectangular {
                let plan = WidgetPlan(for: family, .init(content: try content(mood), size: size, isFlat: isFlat))
                let number = try #require(plan.number), frog = try #require(plan.frog)
                // Measured in his picture: nothing above his hand lies further left than 0.245 of his width.
                let edge = isFlat ? frog.x + 0.245 * frog.width : frog.eye
                guard number.x + number.figure.digits > edge - 4 else { continue }
                let hidden = max(0, number.bottom - (frog.rim - frog.height)) / number.figure.height
                #expect(hidden <= (isFlat ? 0 : WidgetPlan.frogMayCover) + 0.001, "\(size) flat \(isFlat)")
            }
        }
    }

    // MARK: The Lock Screen

    /// A margin of the system once left 5 points for it.
    @Test(arguments: Sizes.rectangular, typeSizes)
    func theNumberIsTheLargestOnTheLockScreen(size: CGSize, typeSize: DynamicTypeSize) throws {
        for content in try lockScreenContents() {
            let plan = WidgetPlan(for: .rectangular, .init(
                content: content, size: size, isFlat: true, typeSize: typeSize))
            let number = try #require(plan.number)
            #expect(number.figure.height >= 20, "\(content.place) \(number.figure.height)")
            // Without a place the words may grow as large as the question mark.
            #expect(content.state == .noPlace || plan.lines.allSatisfy { $0.type.size < number.figure.height })
        }
    }

    /// Every part inside the frame, the mark and all words free of the frog and of the number.
    @Test(arguments: Sizes.rectangular, typeSizes)
    func nothingCoversAWordOnTheLockScreen(size: CGSize, typeSize: DynamicTypeSize) throws {
        for content in try lockScreenContents() {
            let plan = WidgetPlan(for: .rectangular, .init(
                content: content, size: size, isFlat: true, typeSize: typeSize))
            let number = try #require(plan.number), frog = try #require(plan.frog)
            let figure = CGRect(x: number.x, y: number.y, width: number.figure.width, height: number.figure.height)
            let mark = plan.mark.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
            // Above the rim his head, under it his hands. Between them there is only the rim.
            let hand = frog.width * 0.21
            let fingers = frog.frame.maxY - frog.rim
            let body = [
                CGRect(x: frog.eyeEdge, y: frog.frame.minY, width: frog.width * 0.51, height: frog.height),
                CGRect(x: frog.x, y: frog.rim, width: hand, height: fingers),
                CGRect(x: frog.frame.maxX - hand, y: frog.rim, width: hand, height: fingers),
            ]
            let whole = CGRect(origin: .zero, size: size)
            let note = "\(content.place) \(content.source)"
            #expect(([figure, frog.frame] + [mark].compactMap(\.self)).allSatisfy(whole.contains), "\(note)")
            // From the top of the capitals to the baseline. Only what hangs deeper may lie over it.
            let letters = plan.lines.map { line in
                let top = line.frame.midY - 0.35 * line.type.size
                return (line.text, CGRect(
                    x: line.frame.minX, y: top, width: line.frame.width, height: 0.705 * line.type.size))
            }
            for (text, frame) in letters + [mark].compactMap(\.self).map({ ("mark", $0) }) {
                #expect(!body.contains { $0.intersects(frame) }, "\(note) the frog lies on \(text)")
                #expect(!figure.intersects(frame), "\(note) the number lies on \(text)")
                #expect(text == "mark" || mark?.intersects(frame) != true, "\(note) the mark lies on \(text)")
            }
            #expect(plan.lines.allSatisfy { $0.type.size >= WidgetType.smallest })
            // A "y" hangs 0.21 of the size below its baseline. What leaves the frame is cut off.
            #expect(plan.lines.allSatisfy { $0.frame.midY + (0.355 + 0.21) * $0.type.size <= size.height }, "\(note)")
        }
    }

    /// 9, 21 and -14 degrees, in Fahrenheit up to 102, long names, with the mark alone, with the word "Sample" and with
    /// the time of an old forecast, and all states without weather.
    private func lockScreenContents() throws -> [WidgetContent] {
        var contents = [WidgetContent.noPlace, .removedPlace]
        for place in ["Praha", "Longyearbyen", "Ústí nad Labem"] {
            for mood in [SampleMood.sun, .rain, .frost, .heat] {
                for locale in languages {
                    for (source, made) in [(WidgetContent.Source.service, nil), (.sample, nil), (.service, 23.4)] {
                        var content = try content(mood, locale: locale, source: source, made: made)
                        content.place = place
                        contents.append(content)
                    }
                }
            }
            var asleep = WidgetContent(state: .asleep)
            asleep.place = place
            contents.append(asleep)
        }
        return contents
    }

    /// The widths at which a warning has no room at 11 points, so that it is not quoted, with the mark alone and with
    /// the word "Sample" beside it. At all others it stands as it came.
    @Test(arguments: [
        ("Silný vítr", "Severity: severe", "Český hydrometeorologický ústav", [137, 144, 141], [137, 144, 141]),
        ("Severe Thunderstorm Warning", "Severity: severe", "National Weather Service", [], []),
        ("Sample warning: strong wind", "Severity: moderate", "Sample Weather Service", [], [137, 144, 141]),
        ("Sample warning: violent thunderstorms", "Severity: extreme", "Sample Weather Service",
         [148, 156, 137, 144, 141, 146], [148, 156, 137, 144, 141, 146]),
    ] as [(String, String, String, [CGFloat], [CGFloat])])
    func aWarningStaysLegibleOnTheLockScreen(
        title: String, severity: String, agency: String, tooLow: [CGFloat], tooLowInSample: [CGFloat]
    ) throws {
        for (source, tooLow) in [(WidgetContent.Source.service, tooLow), (.sample, tooLowInSample)] {
            var content = try content(.rain, source: source)
            let warning = WidgetContent.Warning(title: title, severity: severity, agency: agency)
            content.warning = warning
            let plans = Sizes.rectangular.map {
                WidgetPlan(for: .rectangular, .init(content: content, size: $0, isFlat: true))
            }
            #expect(plans.filter { !isQuoted(warning, in: $0) }.map(\.size.width) == tooLow, "\(source)")
            for plan in plans {
                #expect(plan.lines.allSatisfy { $0.type.size >= WidgetType.smallest }, "\(source) \(plan.size)")
                let mark = try #require(plan.mark)
                let frame = CGRect(x: mark.x, y: mark.y, width: mark.width, height: mark.height)
                #expect(CGRect(origin: .zero, size: plan.size).contains(frame))
                #expect(
                    !plan.lines.contains { $0.frame.insetBy(dx: 0, dy: 2).intersects(frame) },
                    "\(source) \(plan.size)")
            }
        }
    }

    /// Where there is room it is as drawn.
    @Test(arguments: [CGSize(width: 172, height: 76), CGSize(width: 162, height: 72)])
    func theFullLockScreenIsAsDrawn(size: CGSize) throws {
        let plan = WidgetPlan(for: .rectangular, .init(content: try content(.sun), size: size, isFlat: true))
        #expect(plan.lines.first?.frame.origin == CGPoint(x: 1, y: 0))
        #expect(plan.lines.last?.y == size.height - 18)
        #expect(plan.number?.y == 20 && plan.number?.figure.height == size.height - 51)
        #expect(plan.frog == .init(x: size.width - 93, rim: size.height - 27, width: 92))
    }

    /// A warning as well: the mark beside the severity, else at the lower edge, even where another place for it would
    /// allow larger details.
    @Test(arguments: [
        ("Sample warning: strong wind", "Severity: moderate", WidgetContent.Source.service, 11, 39),
        ("Sample warning: strong wind", "Severity: moderate", .sample, 11, 65),
        ("Severe Thunderstorm Warning", "Severity: severe", .service, 12, 40),
        ("Severe Thunderstorm Warning", "Severity: severe", .sample, 11, 65),
    ] as [(String, String, WidgetContent.Source, CGFloat, CGFloat)])
    func aWarningOnTheFullLockScreenIsAsDrawn(
        title: String, severity: String, source: WidgetContent.Source, details: CGFloat, mark: CGFloat
    ) throws {
        var content = try content(.rain, source: source)
        content.warning = WidgetContent.Warning(
            title: title, severity: severity, agency: "Sample Weather Service")
        let plan = WidgetPlan(for: .rectangular, .init(content: content, size: Sizes.rectangular[0], isFlat: true))
        #expect(plan.titleType?.size == 14)
        #expect(plan.mark?.y == mark)
        #expect(plan.lines.first { $0.text == severity }?.type.size == details)
    }

    /// Neither the frame of the mark nor the word "Sample" touches the ink of a letter, not even of a "p" above.
    @Test(arguments: Sizes.rectangular + [CGSize(width: 158, height: 62), CGSize(width: 143, height: 58)])
    func theMarkTouchesNoLetterOfAWarning(size: CGSize) throws {
        let short = [
            ("Severe Thunderstorm Warning", "Severity: severe", "National Weather Service"),
            ("Sample warning: strong wind", "Severity: moderate", "Sample Weather Service"),
            ("Sample warning: violent thunderstorms", "Severity: extreme", "Sample Weather Service"),
            ("Silné bouřky s krupobitím", "Závažnost: vysoká", "Slovenský hydrometeorologický ústav"),
            ("Povodňová pohotovost", "Závažnost: extrémní", "Český hydrometeorologický ústav"),
        ]
        let all = short + longTitles.map { ($0, "Závažnost: extrémní", "Ukázková meteorologická služba") }
        for source in [WidgetContent.Source.service, .sample] {
            for (title, severity, agency) in all {
                var content = try content(.rain, source: source)
                content.warning = WidgetContent.Warning(title: title, severity: severity, agency: agency)
                let plan = WidgetPlan(for: .rectangular, .init(content: content, size: size, isFlat: true))
                let mark = try #require(plan.mark)
                let frame = CGRect(x: mark.x, y: mark.y, width: mark.width, height: mark.height)
                func ink(_ lines: [WidgetPlan.Line]) -> [CGRect] {
                    lines.flatMap { $0.type.letters(of: $0.text, in: $0.frame) }
                }
                let words = ink(plan.lines.filter { $0.ink == .onWarning })
                let sample = ink(plan.lines.filter { $0.ink == .sky })
                #expect(!words.isEmpty && sample.isEmpty == (source == .service))
                // Half a point of air, because drawing moves a line to the next pixel.
                let space = frame.insetBy(dx: 0, dy: -0.5)
                #expect(!(words + sample).contains { $0.intersects(space) }, "\(source) \(title)")
                #expect(!sample.contains { letter in words.contains { $0.intersects(letter) } }, "\(source) \(title)")
            }
        }
    }

    // MARK: Words

    @Test(arguments: [
        (WidgetLine.Family.small, "en_GB", "Stops at 10:00, back from 12:00 to 19:00."),
        (.small, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00."),
        (.medium, "en_GB", "Stops at 10:00, back from 12:00 to 19:00."),
        (.medium, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00."),
        (.large, "en_GB", "Stops at 10:00, back from 12:00 to 19:00. 6° by midnight."),
        (.large, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00. O půlnoci 6°."),
        // Too long for the Lock Screen. In full or not at all.
        (.rectangular, "en_GB", "Rain 11° 6°"),
        (.rectangular, "cs_CZ", "Rain 11° 6°"),
    ])
    func theRainIsToldInFull(_ family: WidgetLine.Family, locale: String, text: String) throws {
        let content = try content(.rain, locale: locale)
        let plan = WidgetPlan(for: family, .init(content: content, size: Sizes.of(family)[0]))
        #expect(words(plan).contains(text), "\(words(plan))")
    }

    @Test(arguments: WidgetLine.Family.allCases, ["en_GB", "cs_CZ"])
    func aShortSentenceFitsEverywhere(_ family: WidgetLine.Family, locale: String) throws {
        let text = locale == "cs_CZ" ? "Beze srážek do neděle." : "Dry until Sunday."
        for size in Sizes.of(family) {
            let plan = WidgetPlan(for: family, .init(content: try content(.sun, locale: locale), size: size))
            #expect(words(plan).contains(text), "\(size) \(words(plan))")
        }
    }

    /// Larger letters are no reason to say less.
    @Test(arguments: [WidgetLine.Family.small, .medium, .large], typeSizes)
    func largeTextKeepsTheSentence(_ family: WidgetLine.Family, typeSize: DynamicTypeSize) throws {
        for locale in languages {
            let content = try content(.rain, locale: locale)
            let sentence = try #require(content.weather?.sentences.first).replacing("\u{a0}", with: " ")
            for size in Sizes.of(family) {
                let plan = WidgetPlan(for: family, .init(content: content, size: size, typeSize: typeSize))
                // The smallest small ones cannot hold the longest sentence. Then the weather is named instead.
                let isNamed = family == .small && size.width < 150 && words(plan).contains(content.condition)
                #expect(words(plan).contains(sentence) || isNamed, "\(locale) \(size) \(words(plan))")
            }
        }
    }

    @Test func largeTextTakesColumnsAndDaysAway() throws {
        let content = try content(.sun)
        let medium = WidgetPlan(for: .medium, .init(content: content, size: Sizes.medium[0], typeSize: .accessibility1))
        #expect(medium.hours?.lines.count { $0.type.weight == .medium || $0.text == WidgetWords.now } == 3)
        let large = WidgetPlan(for: .large, .init(content: content, size: Sizes.large[0], typeSize: .accessibility1))
        #expect((1...3).contains(large.days?.banks.count ?? 0))
        let drawn = WidgetPlan(for: .large, .init(content: content, size: Sizes.large[0]))
        #expect(drawn.days?.banks.count == 5)
    }

    @Test func aLongNameLosesItsEndAndNothingElse() throws {
        var content = try content(.frost)
        content.place = "Llanfairpwllgwyngyllgogerychwyrndrobwllllantysiliogogogoch"
        for family in WidgetLine.Family.allCases {
            for size in Sizes.of(family) {
                let plan = WidgetPlan(for: family, .init(content: content, size: size))
                let whole = CGRect(origin: .zero, size: size)
                #expect(plan.lines.allSatisfy { whole.insetBy(dx: -0.75, dy: -1.5).contains($0.frame) })
                let cut = plan.lines.filter { $0.type.width(of: $0.text) > $0.frame.width + 0.01 }
                #expect(cut.map(\.text) == [content.place])
            }
        }
    }

    // MARK: Warnings

    /// Also on an iPad mini, where the small one gave up the place and the large one the hours.
    @Test(arguments: [
        ("Severe Thunderstorm Warning", "Severity: severe", "National Weather Service"),
        ("Sample warning: strong wind", "Severity: moderate", "Sample Weather Service"),
        ("Sample warning: violent thunderstorms", "Severity: extreme", "Sample Weather Service"),
    ])
    func aWarningLeavesRoomForThePlaceAndTheHours(title: String, severity: String, agency: String) throws {
        for source in [WidgetContent.Source.service, .sample] {
            var content = try content(.frost, source: source)
            content.warning = WidgetContent.Warning(title: title, severity: severity, agency: agency)
            for size in Sizes.small {
                let plan = WidgetPlan(for: .small, .init(content: content, size: size))
                #expect(words(plan).contains("Praha"), "\(size.width) \(source)")
            }
            for size in Sizes.large {
                #expect(WidgetPlan(for: .large, .init(content: content, size: size)).hours != nil, "\(size.height)")
            }
        }
    }

    /// Every word of it, or none of its title. Then the widget says in its own words that there is one, whose it is if
    /// that fits whole, and where. The last title is longer than any real one, too long for the large widgets too.
    @Test(arguments: WidgetLine.Family.allCases, longTitles + [longTitles.joined(separator: " ") + longTitles[0]])
    func aWarningStandsWholeOrInOurWords(_ family: WidgetLine.Family, title: String) throws {
        let content = try long(title)
        let warning = try #require(content.warning)
        for (size, typeSize) in Sizes.of(family).flatMap({ size in typeSizes.map { (size, $0) } }) {
            let plan = WidgetPlan(for: family, .init(
                content: content, size: size, isFlat: family == .rectangular, typeSize: typeSize))
            if !isQuoted(warning, in: plan) {
                let said = letters(plan.lines.filter { $0.ink == .onWarning }.map(\.text).joined())
                let place = family == .rectangular ? content.place : ""
                #expect(
                    [warning.agency, ""].map { letters(WidgetWords.warning + $0 + place) }.contains(said),
                    "\(size) \(said)")
                #expect(plan.lines.contains { $0.text == content.place }, "\(size)")
            }
            let whole = CGRect(origin: .zero, size: size).insetBy(dx: -0.75, dy: -1.5)
            #expect(plan.lines.allSatisfy { whole.contains($0.frame) }, "\(family) \(size) \(typeSize)")
            #expect(plan.lines.allSatisfy { $0.type.size >= WidgetType.smallest }, "\(family) \(size) \(typeSize)")
            #expect(plan.mark.map { $0.y + $0.height <= size.height + 0.01 } == true)
            #expect(plan.lines.allSatisfy { $0.room != nil || $0.type.width(of: $0.text) <= $0.frame.width + 0.01 })
        }
        #expect(content.spoken.contains("Official warning. \(title). \(warning.severity). \(warning.agency)."))
    }

    /// The type a title of 100 letters ends up with, `nil` where one of them is too long to be quoted.
    @Test(arguments: [
        (WidgetLine.Family.small, [12, 11, nil, nil, nil, nil, nil, nil] as [CGFloat?]),
        (.medium, Array(repeating: 13, count: 13)),
        (.large, [15, 15, 15, 15, 15, 13, 13, 13, 15, 15]),
        (.rectangular, Array(repeating: nil, count: 11)),
    ], [WidgetContent.Source.service, .sample])
    func howSmallALongTitleGets(
        _ expected: (family: WidgetLine.Family, least: [CGFloat?]), source: WidgetContent.Source
    ) throws {
        let sizes = try Sizes.of(expected.family).map { size -> CGFloat? in
            let types = try longTitles.map { title -> CGFloat? in
                let content = try long(title, source: source)
                let plan = WidgetPlan(
                    for: expected.family,
                    .init(content: content, size: size, isFlat: expected.family == .rectangular))
                return isQuoted(try #require(content.warning), in: plan) ? plan.titleType?.size : nil
            }
            return types.contains(nil) ? nil : types.compactMap(\.self).min()
        }
        #expect(sizes == expected.least, "\(sizes)")
    }

    /// Our own words leave room for the agency, the place and the temperature, and for the frog down to an iPad mini.
    /// The Czech ones are longer and take a second line on the smallest.
    @Test(arguments: Sizes.small, ["Official warning", "Oficiální výstraha"])
    func ourWordsLeaveRoomForTheRest(size: CGSize, title: String) throws {
        var content = try long(longTitles.joined())
        content.warning?.title = title
        content.warning?.severity = ""
        content.warning?.isOurs = true
        let plan = WidgetPlan(for: .small, .init(content: content, size: size))
        #expect(words(plan).contains("\(title) Ukázková meteorologická služba"), "\(words(plan))")
        #expect(plan.lines.contains { $0.text == title } == (title == WidgetWords.warning || size.width >= 146))
        #expect(plan.lines.contains { $0.text == content.place } && (plan.number != nil || words(plan).contains("9°")))
        #expect((plan.frog != nil) == (size.width >= 146))
    }

    /// The name of the place loses its end before the agency goes, and no letter lies on the mark. Only the word
    /// "Sample" of a test build takes the agency's room on the lowest.
    @Test(arguments: Sizes.rectangular, [WidgetContent.Source.service, .sample])
    func ourWordsAndALongNameOnTheLockScreen(size: CGSize, source: WidgetContent.Source) throws {
        var content = try long(longTitles[0], source: source)
        content.place = "Llanfairpwllgwyngyllgogerychwyrndrobwllllantysiliogogogoch"
        let plan = WidgetPlan(for: .rectangular, .init(content: content, size: size, isFlat: true))
        let whole = CGRect(origin: .zero, size: size)
        #expect(plan.lines.allSatisfy { whole.insetBy(dx: -0.75, dy: -1.5).contains($0.frame) })
        #expect(plan.lines.contains { $0.text == content.place } && plan.lines[0].text == WidgetWords.warning)
        let hasAgency = words(plan).contains("\(WidgetWords.warning) Ukázková meteorologická služba")
        #expect(hasAgency == (source == .service || size.height >= 60), "\(words(plan))")
        let mark = try #require(plan.mark)
        let frame = CGRect(x: mark.x, y: mark.y, width: mark.width, height: mark.height)
        #expect(whole.contains(frame))
        #expect(!plan.lines.contains { $0.frame.insetBy(dx: 0, dy: 2).intersects(frame) })
    }

    /// Titles and agencies as they are really called, and as long as their words get.
    @Test(arguments: WidgetLine.Family.allCases, [
        ("Severe Thunderstorm Warning", "National Weather Service"),
        ("Povodňová pohotovost", "Český hydrometeorologický ústav"),
        ("Silné bouřky s krupobitím", "Slovenský hydrometeorologický ústav"),
        ("Silný vítr", "Český hydrometeorologický ústav"),
    ])
    func noWordOfAWarningIsTorn(_ family: WidgetLine.Family, words: (title: String, agency: String)) throws {
        var content = try content(.rain)
        let warning = WidgetContent.Warning(title: words.title, severity: "Severity: severe", agency: words.agency)
        content.warning = warning
        for (size, typeSize) in Sizes.of(family).flatMap({ size in typeSizes.map { (size, $0) } }) {
            let plan = WidgetPlan(for: family, .init(
                content: content, size: size, isFlat: family == .rectangular, typeSize: typeSize))
            let said = plan.lines.filter { $0.ink == .onWarning }.flatMap { $0.text.split(separator: " ") }
            // What is not quoted says less, but whole words as well.
            let known = warning.wordings.map { Set("\($0.title) \($0.severity) \($0.agency)".split(separator: " ")) }
            let torn = known.map { $0.subtracting(said) }.min { $0.count < $1.count } ?? []
            #expect(torn.isEmpty, "\(family) \(size) \(typeSize) \(torn)")
        }
    }

    /// From what the service says to what stands on the widget, word for word.
    @Test(arguments: WidgetLine.Family.allCases, OfficialWarning.Severity.allCases)
    func anOfficialWarningIsShownAsItCame(
        _ family: WidgetLine.Family, severity: OfficialWarning.Severity
    ) throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let moment = SampleMood.rain.moment
        let made = Forecast.sample(.rain, at: coordinate, date: moment, timeZone: zone)
        let official = OfficialWarning(
            agency: "Agency of the Hills", summary: "Strong wind on the ridges", region: "Hills", severity: severity,
            detailsURL: URL(filePath: "/warning"))
        let forecast = Forecast(
            place: coordinate, fetchedAt: moment, current: made.current, hours: made.hours, days: made.days,
            warnings: Expiring(
                WarningReport(coverage: .available, warnings: [official]), expires: moment.addingTimeInterval(3600)))
        let content = WidgetContent(
            place: Place(kind: .pin(id: UUID(), name: "Praha", near: nil), coordinate: coordinate), forecast: forecast,
            at: moment, timeZone: zone, source: .service, format: WeatherFormat(locale: Locale(identifier: "en_GB")))
        for size in Sizes.of(family) {
            let plan = WidgetPlan(for: family, .init(content: content, size: size, isFlat: family == .rectangular))
            let said = plan.lines.filter { $0.ink == .onWarning }.map(\.text).joined(separator: " ")
            #expect(said.contains("Strong wind on the ridges Severity: \(severity) Agency of the Hills"), "\(said)")
        }
        #expect(content.spoken.contains(
            "Official warning. Strong wind on the ridges. Severity: \(severity). Agency of the Hills."))
    }

    @Test func aUnitIsNotBrokenAtItsSlash() {
        let type = WidgetType(size: 11, line: 13)
        for width in stride(from: 60.0, through: 160, by: 1) {
            let lines = type.lines(of: "Nárazy větru přes 90 km/h zde", width: width)
            #expect(lines.contains { $0.contains("km/h") }, "\(lines)")
            #expect(lines.joined(separator: " ") == "Nárazy větru přes 90 km/h zde")
        }
    }

    /// Frog first, then the temperature.
    @Test func whatGivesWayToALongTitle() throws {
        let size = Sizes.small[0]
        func plan(_ title: String) throws -> WidgetPlan {
            WidgetPlan(for: .small, .init(content: try long(title), size: size))
        }
        let short = try plan("Silný vítr")
        #expect(short.frog != nil)
        let whole = try plan(longTitles[0])
        #expect(whole.frog == nil && whole.number == nil)
        #expect(whole.sheets.first?.frame == CGRect(origin: .zero, size: size))
        let titles = (1...10).map { String(longTitles[0].prefix($0 * 10)) }
        let steps = try titles.map { title -> Int in
            let plan = try plan(title)
            if plan.frog != nil { return 0 }
            return plan.lines.contains { $0.text == "9°" } ? 1 : 2
        }
        #expect(steps == steps.sorted(), "\(steps)")
        #expect(Set(steps) == [0, 1, 2], "\(steps)")
    }

    // MARK: An old forecast

    /// Everything else stands where it stands without the time. Only the name of a place gives way, and only where it
    /// shares its line with the time.
    @Test(arguments: WidgetLine.Family.allCases, typeSizes)
    func theTimeOfAnOldForecastMovesNothing(_ family: WidgetLine.Family, typeSize: DynamicTypeSize) throws {
        for (place, mood) in [("Praha", SampleMood.clearNight), ("Ústí nad Labem", .frost), ("Praha", .rain)] {
            for (locale, made) in [("en_GB", 23.4), ("cs_CZ", 23.4), ("en_US", 23.4), ("en_US", 10.4), ("en_US", 23)] {
                var old = try content(mood, locale: locale, made: made)
                old.place = place
                var fresh = old
                fresh.made = nil
                for (size, isFlat) in Sizes.of(family).flatMap({ size in [(size, false), (size, true)] })
                where isFlat || family != .rectangular {
                    let plans = [fresh, old].map {
                        WidgetPlan(for: family, .init(content: $0, size: size, isFlat: isFlat, typeSize: typeSize))
                    }
                    let note = "\(place) \(locale) \(size) flat \(isFlat)"
                    #expect(plans[0].number == plans[1].number && plans[0].frog == plans[1].frog, "\(note)")
                    #expect(plans[0].sheets == plans[1].sheets && plans[0].mark == plans[1].mark, "\(note)")
                    #expect(plans[0].hours == plans[1].hours && plans[0].days == plans[1].days, "\(note)")
                    #expect(plans[0].lines.filter { $0.text != place }
                        == plans[1].lines.filter { $0.text != place && !isTime($0, of: old) }, "\(note)")
                    let names = plans.map { plan in plan.lines.first { $0.text == place } }
                    let sharesLine = family == .large || family == .rectangular && size.height < 71
                    #expect(names[1] != nil && (sharesLine || names[0] == names[1]), "\(note)")
                    let problems = try problems(with: old, in: plans[1])
                    #expect(problems.isEmpty, "\(note)")
                }
            }
        }
    }

    private func isTime(_ line: WidgetPlan.Line, of content: WidgetContent) -> Bool {
        guard let made = content.made else { return false }
        return [made.text, made.clock, made.shortClock].contains(line.text)
    }

    /// Whether the time stands there whole, and what its ink touches.
    private func problems(with content: WidgetContent, in plan: WidgetPlan) throws -> [String] {
        let time = try #require(plan.lines.last { isTime($0, of: content) })
        let mark = try #require(plan.mark)
        func ink(_ line: WidgetPlan.Line) -> [CGRect] { line.type.letters(of: line.text, in: line.frame) }
        let own = ink(time) + plan.clocks
        var problems: [String] = []
        // The symbol stands wherever the word "Forecast" does not.
        if plan.clocks.isEmpty != (time.text == content.made?.text) { problems.append("symbol") }
        if time.type != WidgetPlan.MarkWord.type || time.ink != mark.ink || time.room != nil { problems.append("type") }
        if !own.allSatisfy(CGRect(origin: .zero, size: plan.size).insetBy(dx: 0.4, dy: 0).contains) {
            problems.append("edge")
        }
        func check(_ name: String, _ others: [CGRect], air: CGFloat = 0) {
            if own.contains(where: { one in others.contains { $0.insetBy(dx: -air, dy: -air).intersects(one) } }) {
                problems.append(name)
            }
        }
        check("mark", [CGRect(x: mark.x, y: mark.y, width: mark.width, height: mark.height)])
        for line in plan.lines where line != time { check(line.text, ink(line), air: 0.4) }
        for line in (plan.hours?.lines ?? []) + (plan.days?.lines ?? []) { check(line.text, [line.frame]) }
        if let number = plan.number {
            let figure = number.figure
            check("number", [CGRect(x: number.x, y: number.y, width: figure.width, height: figure.height)])
        }
        if let frog = plan.frog { check("frog", outline(of: frog)) }
        return problems
    }

    /// What he covers, in 32 strips from left to right, measured in his picture of 128 points.
    private func outline(of frog: WidgetPlan.Frog) -> [CGRect] {
        let tops = [
            113.5, 103, 83, 80, 77.5, 76, 80.5, 80.5, 18.5, 10.5, 8, 6, 13.5, 27, 38, 39,
            39, 38, 26, 13.5, 6, 9.5, 13.5, 23.5, 80.5, 80.5, 76, 77.5, 79.5, 82.5, 103, 113.5,
        ]
        let feet = [
            117.5, 121, 112, 101.5, 100.5, 111.5, 98, 96.5, 95.5, 95, 95, 95, 95, 95, 95, 95,
            95, 95, 95, 95, 95, 95, 95, 95, 96.5, 98, 111.5, 100.5, 101.5, 112, 121, 117.5,
        ]
        return zip(tops, feet).enumerated().map { index, strip in
            CGRect(
                x: frog.x + (0.015 + 0.03 * CGFloat(index)) * frog.width, y: frog.frame.minY + strip.0 * frog.scale,
                width: 0.03 * frog.width, height: (strip.1 - strip.0) * frog.scale)
        }
    }

    /// In words wherever they have room, which is beside the name on the large one.
    @Test func howTheTimeIsSaid() throws {
        func time(
            _ family: WidgetLine.Family, _ size: CGSize, _ locale: String, made: Double = 23.4
        ) throws -> String? {
            let content = try content(.clearNight, locale: locale, made: made)
            let plan = WidgetPlan(for: family, .init(content: content, size: size))
            let text = plan.lines.first { isTime($0, of: content) }?.text.replacing("\u{202f}", with: " ")
            return text.map { plan.clocks.isEmpty ? $0 : "+ \($0)" }
        }
        #expect(try time(.large, Sizes.large[0], "en_GB") == "Forecast from 23:24")
        #expect(try time(.large, Sizes.large[0], "en_US") == "Forecast from 11:24 PM")
        #expect(try time(.large, Sizes.large[0], "cs_CZ") == "Předpověď ze 23:24")
        for size in Sizes.small { #expect(try time(.small, size, "cs_CZ") == "+ 23:24") }
        for size in Sizes.medium { #expect(try time(.medium, size, "en_US") == "+ 11:24 PM") }
        for size in Sizes.rectangular { #expect(try time(.rectangular, size, "en_GB") == "+ 23:24") }
        // The Lock Screen has room for all of it too, under the mark as well as beside the name.
        for size in Sizes.rectangular { #expect(try time(.rectangular, size, "en_US") == "+ 11:24 PM") }
        for size in Sizes.rectangular { #expect(try time(.rectangular, size, "en_US", made: 10.4) == "+ 10:24 AM") }
        // The minutes go where they have no room, and never "PM" alone: "11:24" would be this morning.
        #expect(try Sizes.small.map { try time(.small, $0, "en_US") }
            == Array(repeating: "+ 11:24 PM", count: 4) + Array(repeating: "+ 11 PM", count: 4))
        #expect(try Sizes.small.map { try time(.small, $0, "en_US", made: 10.4) }
            == Array(repeating: "+ 10:24 AM", count: 4) + Array(repeating: "+ 10 AM", count: 4))
    }

    /// On nearly every 12-hour clock there is, the longest and the shortest time stand inside the widget, clear of its
    /// round corners.
    @Test(arguments: [WidgetLine.Family.small, .rectangular])
    func noTimeOfATwelveHourClockIsCut(_ family: WidgetLine.Family) throws {
        let locales = (Locale.availableIdentifiers + ["cs_CZ@hours=h12", "en_KR"])
            .filter { [.oneToTwelve, .zeroToEleven].contains(Locale(identifier: $0).hourCycle) }
        #expect(locales.count > 100)
        // These write half a sentence. As the app speaks only English and Czech, the system never gives it one.
        let long = ["as", "bem", "bo", "brx", "byn", "ee", "kab", "kok_Latn", "naq", "xnr"]
        let corner: CGFloat = 26
        for locale in locales where !long.contains(where: { locale == $0 || locale.hasPrefix($0 + "_") }) {
            for made in [0.4, 10.4, 12.4, 23.4] {
                let content = try content(.clearNight, locale: locale, made: made)
                for size in Sizes.of(family) {
                    let plan = WidgetPlan(for: family, .init(
                        content: content, size: size, isFlat: family == .rectangular))
                    let problems = try problems(with: content, in: plan)
                    // The symbol may be missing, and high signs of other scripts may touch the mark or the frog.
                    let isOurs = ["en_", "cs_"].contains { locale.hasPrefix($0) }
                    let time = try #require(plan.lines.last { isTime($0, of: content) })
                    #expect(!problems.contains { $0 == "edge" || isOurs && $0 != "symbol" }, "\(size) \(locale)")
                    guard family == .small else { continue }
                    let ink = time.type.letters(of: time.text, in: time.frame)
                    let right = ink.map(\.maxX).max() ?? 0, foot = ink.map(\.maxY).max() ?? 0
                    let far = hypot(max(0, right - size.width + corner), max(0, foot - size.height + corner))
                    #expect(far < corner - 1, "\(size) \(locale) \(time.text)")
                }
            }
        }
    }

    /// In a test build the time takes the place of the word "Sample".
    @Test(arguments: WidgetLine.Family.allCases)
    func theTimeStandsInPlaceOfTheWordSample(_ family: WidgetLine.Family) throws {
        let size = Sizes.of(family)[0]
        let sample = WidgetPlan(for: family, .init(content: try content(.sun, source: .sample), size: size))
        #expect(words(sample).contains("Sample") && sample.clocks.isEmpty)
        let old = WidgetPlan(for: family, .init(content: try content(.sun, source: .sample, made: 23.4), size: size))
        #expect(!words(old).contains("Sample") && words(old).contains("23:24"))
        // Beside the frog that sleeps there is no forecast that could be old.
        var asleep = WidgetContent(state: .asleep)
        asleep.source = .sample
        #expect(asleep.markWord() == nil)
    }

    /// Warnings are never carried on, but a service may let one live for longer than its hours.
    @Test(arguments: WidgetLine.Family.allCases)
    func theTimeBesideAWarning(_ family: WidgetLine.Family) throws {
        for (title, severity, agency) in [
            ("Severe Thunderstorm Warning", "Severity: severe", "National Weather Service"),
            ("Silné bouřky s krupobitím", "Závažnost: vysoká", "Slovenský hydrometeorologický ústav"),
            (longTitles[0], "Závažnost: extrémní", "Ukázková meteorologická služba"),
        ] {
            for locale in languages {
                var content = try content(.rain, locale: locale, made: 23.4)
                content.warning = WidgetContent.Warning(title: title, severity: severity, agency: agency)
                for size in Sizes.of(family) {
                    let plan = WidgetPlan(for: family, .init(
                        content: content, size: size, isFlat: family == .rectangular))
                    let problems = try problems(with: content, in: plan)
                    #expect(problems.isEmpty, "\(size) \(title) \(locale)")
                }
            }
        }
    }

    // MARK: Hours and days

    /// Every column says what its hour says, one under the other.
    @Test(arguments: [WidgetLine.Family.medium, .large], SampleMood.allCases)
    func theHoursSayWhatTheyWereGiven(_ family: WidgetLine.Family, mood: SampleMood) throws {
        let content = try content(mood)
        let weather = try #require(content.weather)
        for size in Sizes.of(family) {
            let strip = try #require(WidgetPlan(for: family, .init(content: content, size: size)).hours)
            // The hours themselves stand in one row, in order.
            let hours = strip.lines.filter { $0.y == strip.base }
            #expect(hours.count >= 3 && hours.map(\.x) == hours.map(\.x).sorted())
            for (hour, column) in zip(hours, weather.hours.columns) {
                let own = strip.lines.filter { abs($0.x - hour.x) < 3 }
                #expect(hour.text == (column.isNow ? WidgetWords.now : column.label))
                #expect(own.filter { $0.ink == .blue }.map(\.text) == [column.chance].compactMap(\.self), "\(size)")
                #expect(own.filter { $0.y < strip.base }.map(\.text) == (column.showsFigure ? [column.figure] : []))
                #expect(strip.symbols.filter { abs($0.middle.x - hour.x) < 3 }.map(\.name)
                    == (column.showsSymbol ? [column.symbolName] : []))
            }
        }
    }

    @Test(arguments: SampleMood.allCases)
    func theDaysSayWhatTheyWereGiven(_ mood: SampleMood) throws {
        let content = try content(mood)
        let weather = try #require(content.weather)
        for size in Sizes.large {
            guard let river = WidgetPlan(for: .large, .init(content: content, size: size)).days else { continue }
            for (bank, day) in zip(river.banks, weather.days) {
                let row = river.lines.filter { abs($0.frame.midY - bank.y) < 1 }
                    .sorted { $0.frame.minX < $1.frame.minX }
                let expected = [day.name, day.chance, day.lowText, day.highText].compactMap(\.self)
                #expect(row.map(\.text) == expected, "\(size)")
                #expect(river.symbols.first { abs($0.middle.y - bank.y) < 1 }?.name == day.symbolName)
                #expect(bank.low <= bank.high)
            }
        }
    }

    /// Beside a missing hour the columns stand closer than the rest.
    @Test(arguments: [WidgetLine.Family.medium, .large], DynamicTypeSize.allCases)
    func theHoursStandApart(_ family: WidgetLine.Family, typeSize: DynamicTypeSize) throws {
        for (mood, locale) in [(SampleMood.missingHours, "en_US"), (.missingHours, "cs_CZ"), (.rain, "en_US")] {
            let content = try content(mood, locale: locale)
            for size in Sizes.of(family) {
                let plan = WidgetPlan(for: family, .init(content: content, size: size, typeSize: typeSize))
                let strip = try #require(plan.hours)
                let hours = strip.lines.filter { $0.y == strip.base }.map(\.frame)
                for (left, right) in zip(hours, hours.dropFirst()) {
                    #expect(right.minX - left.maxX >= 3.99, "\(mood) \(locale) \(size)")
                }
            }
        }
    }

    /// 12:00 to 15:00 are missing.
    @Test func aGapDoesNotCostTheLastHours() throws {
        let plan = WidgetPlan(for: .large, .init(content: try content(.missingHours), size: Sizes.large[0]))
        let strip = try #require(plan.hours)
        #expect(strip.lines.filter { $0.y == strip.base }.map(\.text) == [WidgetWords.now, "11", "17", "19", "21"])
    }

    /// A wet hour whose column has no hour of its own is drawn too, on the line between its neighbours.
    @Test func aWetHourBesideAMissingOneIsDrawn() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let format = WeatherFormat(locale: Locale(identifier: "en_GB"))
        let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let moment = SampleMood.rain.moment
        let made = Forecast.sample(.rain, at: coordinate, date: moment, timeZone: zone)
        // 9:00 is the running hour. 13:00 is missing, 14:00 is wet.
        let hours = try #require(made.hours).value.filter { hour in
            abs(hour.date.timeIntervalSince(moment) - 4 * 3600 + 41 * 60) > 60
        }
        let headline = try #require(made.headline(at: moment))
        let strip = WidgetHours(
            hours: hours, headline: headline, now: moment, timeZone: zone, count: 5, format: format)
        let frame = CGRect(x: 0, y: 0, width: 200, height: 80)
        let plan = HoursPlan(strip, frame: frame, columns: 5, scale: 1, now: "Now")
        let hour = try #require(plan.lines.first { $0.text == "13" })
        #expect(plan.lines.contains { $0.ink == .blue && $0.x == hour.x && $0.text == "90%" })
        #expect(plan.points.allSatisfy { frame.contains($0) })
    }

    /// With few hours left the line ends with the last column.
    @Test(arguments: 1...9)
    func theLineStaysInTheStrip(count: Int) throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let moment = SampleMood.sun.moment
        let made = Forecast.sample(.sun, at: coordinate, date: moment, timeZone: zone)
        let hours = try #require(made.hours).value.filter { $0.date.addingTimeInterval(3600) > moment }.prefix(count)
        let strip = WidgetHours(
            hours: Array(hours), headline: try #require(made.headline(at: moment)), now: moment, timeZone: zone,
            count: 5, format: WeatherFormat(locale: Locale(identifier: "en_GB")))
        let frame = CGRect(x: 0, y: 0, width: 200, height: 80)
        let plan = HoursPlan(strip, frame: frame, columns: 5, scale: 1, now: "Now")
        #expect(plan.points.allSatisfy { frame.contains($0) }, "\(plan.points)")
        #expect(plan.stops.allSatisfy { (0...1).contains($0.share) })
    }

    // MARK: What VoiceOver says

    @Test func theWidgetIsReadInWholeSentences() throws {
        let sun = try content(.sun).spoken
        #expect(sun == "Praha. Mostly clear. 21 degrees Celsius. Low 13°, high 27°. Dry until Sunday. "
            + "Warmest at 16:00. Apple Weather.")
        #expect(try content(.sun, source: .sample).spoken.hasSuffix(" Sample, not real weather."))
        let old = try content(.clearNight, made: 23.4).spoken
        #expect(old.hasSuffix(" Forecast from 23:24. Apple Weather."))
        #expect(try content(.clearNight, locale: "cs_CZ", made: 23.4).spoken.contains(" Předpověď ze 23:24. "))
        #expect(WidgetContent.noPlace.spoken == "Find a town. Pick a town, and the frog will tell you its weather.")
        #expect(WidgetContent.removedPlace.spoken
            == "Choose a place. Its place was removed. Edit the widget to choose another.")
        var asleep = WidgetContent(state: .asleep)
        asleep.place = "Praha"
        #expect(asleep.spoken == "Praha. The weather is unavailable right now.")
    }

    /// Before anything is known there is not even a place.
    @Test func thePlaceholderDoesNotBeginWithAStop() {
        #expect(WidgetContent(state: .asleep).spoken == "The weather is unavailable right now.")
    }

    /// The mark stands on the margin: left on the small widget, right on the others.
    @Test func theMarkIsHeldAtItsMargin() throws {
        for family in WidgetLine.Family.allCases {
            for content in [try content(.sun), try long(longTitles[0]), try long("Vítr")] {
                for size in Sizes.of(family) {
                    let plan = WidgetPlan(for: family, .init(
                        content: content, size: size, isFlat: family == .rectangular))
                    let mark = try #require(plan.mark)
                    #expect(mark.side == (mark.x + mark.width / 2 < size.width / 2 ? .leading : .trailing))
                }
            }
        }
    }

    // MARK: Without weather

    @Test(arguments: WidgetLine.Family.allCases)
    func withoutWeatherThereIsNoneToSee(_ family: WidgetLine.Family) throws {
        var asleep = WidgetContent(state: .asleep)
        asleep.place = "Praha"
        for content in [asleep, .noPlace, .removedPlace] {
            for size in Sizes.of(family) {
                for typeSize in typeSizes {
                    let plan = WidgetPlan(for: family, .init(content: content, size: size, typeSize: typeSize))
                    #expect(plan.mark == nil && plan.hours == nil && plan.days == nil)
                    #expect(plan.frog != nil && plan.number != nil)
                    #expect(!plan.lines.contains { $0.text.contains("°") })
                    let whole = CGRect(origin: .zero, size: size).insetBy(dx: -0.75, dy: -1.5)
                    #expect(plan.lines.allSatisfy { whole.contains($0.frame) }, "\(family) \(size) \(typeSize)")
                }
            }
        }
    }

    @Test func anExpiredForecastIsNotShown() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let place = Place(kind: .pin(id: UUID(), name: "Praha", near: nil), coordinate: coordinate)
        let moment = SampleMood.frost.moment
        let forecast = Forecast.sample(.frost, at: coordinate, date: moment, timeZone: zone)
        func state(_ date: Date) -> WidgetContent {
            WidgetContent(place: place, forecast: forecast, at: date, timeZone: zone, source: .service,
                format: WeatherFormat())
        }
        #expect(state(moment).weather != nil && state(moment).warning != nil)
        #expect(state(moment.addingTimeInterval(3600)).state == .asleep)
        #expect(state(moment.addingTimeInterval(3600)).warning == nil)
    }

    @Test func linksLeadToThePlaceAndToItsWarnings() throws {
        let plain = try content(.sun)
        #expect(plain.warningLink == nil)
        #expect(plain.link.flatMap(PlaceLink.init)?.place == plain.placeID)
        let warned = try content(.frost, hasWarning: true)
        #expect(warned.warningLink.flatMap(PlaceLink.init)?.page == .warnings)
        #expect(WidgetContent.noPlace.link == nil)
    }

    // MARK: Colours

    /// The frog's own dusk has to carry its words as the skies of the weather do.
    @Test(arguments: [true, false])
    func whatIsSaidAsleepCanBeRead(isDark: Bool) {
        let palette = Palette.asleep(isDark: isDark)
        func light(_ color: LinearColor) -> Double { 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue }
        func contrast(_ one: LinearColor, _ other: LinearColor) -> Double {
            let pair = [light(one), light(other)].sorted()
            return (pair[1] + 0.05) / (pair[0] + 0.05)
        }
        // The place stands in the upper quarter.
        for x in stride(from: 0.0, through: 1, by: 0.1) {
            #expect(contrast(palette.words, SkyField.light(of: palette.sky, x: x, y: 0.2)) >= 4.5)
        }
        #expect(contrast(palette.ink, palette.paper) >= 4.5 && contrast(palette.ink, palette.lit) >= 4.5)
    }
}
