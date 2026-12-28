import SwiftUI
import WeatherFrogKit

extension WidgetPlan {
    static func medium(_ request: Request) -> WidgetPlan? {
        for scale in request.scales {
            if let plan = medium(request, scale: scale, isLast: scale == 1) { return plan }
        }
        return nil
    }

    private static func medium(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        let left = (width * 0.43).rounded()
        let sheet = width - left
        let rim = (height * 0.335).rounded()
        let hasMark = content.weather != nil
        let markX = width - 14 - 13 * Mark.ratio

        var plan = WidgetPlan(size: request.size)
        plan.horizon = height * 1.16
        plan.sunnyHorizon = height * 0.66
        if hasMark {
            let frog = min(150, (markX - 6 - left - 12) / 0.76)
            plan.frog = Frog(x: markX - 6 - 0.76 * frog, rim: rim, width: frog)
        } else {
            let frog = min(150, sheet * 0.72)
            plan.frog = Frog(x: left + (sheet - frog) / 2, rim: rim, width: frog)
        }
        plan.sheets = [Sheet(frame: CGRect(x: left, y: rim, width: sheet, height: height - rim), corner: 26, fall: 90)]

        // The left side: the place, the number, a sentence.
        let top = content.state == .noPlace ? 26 : 23 + 19 * scale
        let type = WidgetType(size: 13, line: 16).scaled(scale)
        var numberHeight: CGFloat
        switch content.state {
        case .noPlace: numberHeight = 104
        case .asleep: numberHeight = min(92, height - 16 - top)
        case .weather(let weather):
            guard let words = mediumWords(weather, content, type: type, width: left - 22, isLast: isLast)
            else { return nil }
            numberHeight = min(64, height * 0.38, height - 24 - top - CGFloat(words.texts.count) * type.line)
            guard isLast || numberHeight >= 34 else { return nil }
            plan.add(words.texts, x: 16, y: top + numberHeight + 12, type: words.type, ink: .sky)
            if weather.scenery.backdrop == .frost { plan.horizon = height * 1.26 }
        }
        if content.state != .noPlace {
            plan.addPlace(
                content.place, x: 16, y: 14,
                type: WidgetType(size: 15, line: 19, weight: .semibold, tracking: -0.02).scaled(scale), room: left - 24)
        }
        plan.addNumber(content, x: 16, y: top, height: numberHeight, room: left - 30)

        // The right side.
        switch content.state {
        case .noPlace, .asleep:
            guard plan.addMediumSentence(content, x: left + 18, rim: rim, width: sheet - 34, scale: scale) else {
                return isLast ? plan : nil
            }
        case .weather(let weather):
            if let warning = content.warning { return mediumWarning(warning, plan, request, scale: scale) }
            plan.addMark(content, x: markX, y: 14, height: 13, ink: .sky, sample: .below)
            // On the lowest widgets the air above and below gives way, not the words.
            let missing = min(9, max(0, HoursPlan.least(isWet: weather.hours.isWet) - (height - rim - 26)))
            let above = 16 - missing * 5 / 9, below = 10 - missing * 4 / 9
            plan.hours = HoursPlan(
                weather.hours,
                frame: CGRect(x: left + 6, y: rim + above, width: sheet - 14, height: height - rim - above - below),
                columns: request.typeSize.isAccessibilitySize ? 3 : 5, scale: request.typeSize.widgetScale,
                now: WidgetWords.now)
        }
        return plan
    }

    private static func mediumWords(
        _ weather: WidgetWeather, _ content: WidgetContent, type: WidgetType, width: CGFloat, isLast: Bool
    ) -> (texts: [String], type: WidgetType)? {
        func lines(_ text: String) -> (texts: [String], type: WidgetType)? {
            type.fitted(
                text.keepingShortWords, width: width, most: 3, least: isLast ? WidgetType.smallest : type.size)
        }
        let choice = WidgetLine.choice(for: .medium, sentences: weather.sentences, hasRange: false) { choice in
            if case .sentence(let text) = choice { lines(text) != nil } else { false }
        }
        if case .sentence(let text) = choice { return lines(text) }
        guard isLast || weather.sentences.isEmpty else { return nil }
        return lines(content.condition) ?? (type.lines(of: content.condition, width: width), type)
    }

    /// Whether the words had room.
    private mutating func addMediumSentence(
        _ content: WidgetContent, x: CGFloat, rim: CGFloat, width: CGFloat, scale: CGFloat
    ) -> Bool {
        let title = WidgetType(size: 17, line: 22, weight: .semibold).scaled(scale)
        if content.state == .asleep {
            let texts = title.lines(of: WidgetWords.unavailable, width: width)
            return add(texts, x: x, y: rim + 24, type: title, ink: .ink) <= size.height - 8 && texts.count <= 3
        }
        let request = content.request
        let y = add(title.lines(of: request.title, width: width), x: x, y: rim + 22, type: title, ink: .ink) + 2
        var words = WidgetType(size: 13, line: 17).scaled(scale)
        var texts = words.lines(of: request.sentence, width: width)
        // The lowest widgets have no room for three lines of the drawn size, nor for air under them.
        while scale == 1, words.size > WidgetType.smallest,
              y + CGFloat(texts.count) * words.line > size.height - 12 {
            words = WidgetType(size: words.size - 1, line: words.line - 1.5)
            texts = words.lines(of: request.sentence, width: width)
        }
        return add(texts, x: x, y: y, type: words, ink: .ink2) <= size.height - 6
    }

    // MARK: A warning

    /// Smaller letters first, then the frog goes, then the temperature.
    private static func mediumWarning(
        _ warning: WidgetContent.Warning, _ plan: WidgetPlan, _ request: Request, scale: CGFloat
    ) -> WidgetPlan? {
        let width = request.size.width, height = request.size.height
        let left = plan.sheets[0].frame.minX, rim = plan.sheets[0].frame.minY
        let title = WidgetType(size: 15, line: 18, weight: .bold)
        let smallTitle = WidgetType(size: 13, line: 15, weight: .bold)
        let details = WidgetType(size: 13, line: 17), smallDetails = WidgetType(size: 11, line: 13)

        func choice(_ rim: CGFloat, _ title: WidgetType, _ details: WidgetType, hasFrog: Bool) -> WidgetPlan? {
            var plan = plan
            plan.sheets = [Sheet(
                frame: CGRect(x: left, y: rim, width: width - left, height: height - rim), corner: 26, fall: 90,
                isWarning: true)]
            if !hasFrog { plan.frog = nil }
            let end = plan.add(
                warning, x: left + 18, y: rim + (hasFrog ? 17 : 12), width: width - left - 32, title: title,
                details: details)
            guard end <= height - 8 else { return nil }
            plan.addMark(
                request.content, x: width - 14 - 13 * Mark.ratio, y: 14, height: 13, ink: .sky,
                sample: hasFrog ? .below : .before)
            return plan
        }
        if scale > 1 { return choice(rim, title.scaled(scale), details.scaled(scale), hasFrog: true) }
        return choice(rim, title, details, hasFrog: true)
            ?? choice(rim, title, smallDetails, hasFrog: true)
            ?? choice(rim, smallTitle, smallDetails, hasFrog: true)
            ?? choice(36, smallTitle, smallDetails, hasFrog: false)
            ?? whole(warning, request)
    }
}
