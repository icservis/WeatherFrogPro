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
    static let rectangular = [(172, 76), (153, 68), (160, 72), (157, 72)].map { CGSize(width: $0.0, height: $0.1) }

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

private func content(
    _ mood: SampleMood, locale: String = "en_GB", hasWarning: Bool = false, source: WidgetContent.Source = .service
) throws -> WidgetContent {
    let zone = try #require(TimeZone(identifier: "Europe/Prague"))
    let coordinate = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
    let forecast = Forecast.sample(mood, at: coordinate, date: mood.moment, timeZone: zone)
    var content = WidgetContent(
        place: Place(kind: .pin(id: UUID(), name: "Praha", near: nil), coordinate: coordinate), forecast: forecast,
        at: mood.moment, timeZone: zone, source: source, format: WeatherFormat(locale: Locale(identifier: locale)))
    if !hasWarning { content.warning = nil }
    return content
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

struct WidgetPlanTests {
    @Test(arguments: WidgetLine.Family.allCases, SampleMood.allCases)
    func nothingLeavesTheWidgetAndNoWordsTouch(_ family: WidgetLine.Family, mood: SampleMood) throws {
        for locale in ["en_US", "cs_CZ"] {
            for hasWarning in [false, true] {
                let content = try content(mood, locale: locale, hasWarning: hasWarning)
                guard hasWarning == (content.warning != nil) else { continue }
                for typeSize in [DynamicTypeSize.large, .xxxLarge, .accessibility5] {
                    // The middle text size only at the drawn sizes, to save time.
                    for size in typeSize == .xxxLarge ? Array(Sizes.of(family).prefix(3)) : Sizes.of(family) {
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

    // MARK: Words

    @Test(arguments: [
        (WidgetLine.Family.small, "en_GB", "Stops at 10:00, back from 12:00 to 19:00."),
        (.small, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00."),
        (.medium, "en_GB", "Stops at 10:00, back from 12:00 to 19:00."),
        (.medium, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00."),
        (.large, "en_GB", "Stops at 10:00, back from 12:00 to 19:00. 7° by midnight."),
        (.large, "cs_CZ", "Ustane v 10:00, znovu od 12:00 do 19:00. O půlnoci 7°."),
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

    @Test(arguments: WidgetLine.Family.allCases, longTitles)
    func aWarningIsNeverCutOrReplaced(_ family: WidgetLine.Family, title: String) throws {
        #expect(title.count == 100)
        let content = try long(title)
        let warning = try #require(content.warning)
        for (size, typeSize) in Sizes.of(family).flatMap({ size in typeSizes.map { (size, $0) } }) {
            let plan = WidgetPlan(for: family, .init(
                content: content, size: size, isFlat: family == .rectangular, typeSize: typeSize))
            let said = letters(plan.lines.filter { $0.ink == .onWarning }.map(\.text).joined())
            #expect(said.contains(letters(warning.title + warning.severity + warning.agency)), "\(size) \(said)")
            let whole = CGRect(origin: .zero, size: size).insetBy(dx: -0.75, dy: -1.5)
            #expect(plan.lines.allSatisfy { whole.contains($0.frame) }, "\(family) \(size) \(typeSize)")
            #expect(plan.mark.map { $0.y + $0.height <= size.height + 0.01 } == true)
            #expect(plan.lines.allSatisfy { $0.room != nil || $0.type.width(of: $0.text) <= $0.frame.width + 0.01 })
        }
    }

    /// The type a title of 100 letters ends up with, with the mark alone and with the word "Sample" beside it. The
    /// smaller home screen widgets and the Lock Screen cannot hold one at 11 points together with severity, agency
    /// and mark. There the letters get smaller rather than fewer.
    @Test(arguments: [
        (WidgetLine.Family.small, WidgetContent.Source.service, [12, 11, 10.5, 10.5, 10.5, 9.5, 9.5, 9.5] as [CGFloat]),
        (.small, .sample, [12, 11, 10.5, 10.5, 10.5, 9.5, 9.5, 9.5]),
        (.medium, .service, Array(repeating: 13, count: 13)), (.medium, .sample, Array(repeating: 13, count: 13)),
        (.large, .service, [15, 13, 13, 15, 13, 13, 13, 13, 13, 13]),
        (.large, .sample, [15, 13, 13, 15, 13, 13, 13, 13, 13, 13]),
        (.rectangular, .service, [9.5, 8.5, 9, 8.5]), (.rectangular, .sample, [8.5, 7, 7.5, 7.5]),
    ])
    func howSmallALongTitleGets(
        _ family: WidgetLine.Family, source: WidgetContent.Source, least: [CGFloat]
    ) throws {
        let sizes = try Sizes.of(family).map { size -> CGFloat in
            try longTitles.map { title in
                let content = try long(title, source: source)
                let plan = WidgetPlan(
                    for: family, .init(content: content, size: size, isFlat: family == .rectangular))
                return try #require(plan.titleType).size
            }.min() ?? 0
        }
        #expect(sizes.count == least.count && zip(sizes, least).allSatisfy { $0 >= $1 }, "\(sizes)")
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
        let known = Set((warning.title + " " + warning.severity + " " + warning.agency).split(separator: " "))
        for (size, typeSize) in Sizes.of(family).flatMap({ size in typeSizes.map { (size, $0) } }) {
            let plan = WidgetPlan(for: family, .init(
                content: content, size: size, isFlat: family == .rectangular, typeSize: typeSize))
            let said = plan.lines.filter { $0.ink == .onWarning }.flatMap { $0.text.split(separator: " ") }
            let torn = known.subtracting(said)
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
        #expect(WidgetContent.noPlace.spoken == "Find a town. Pick a town, and the frog will tell you its weather.")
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
        for content in [asleep, .noPlace] {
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
