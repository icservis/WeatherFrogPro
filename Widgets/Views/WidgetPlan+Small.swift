import SwiftUI
import WeatherFrogKit

extension WidgetPlan {
    static func small(_ request: Request) -> WidgetPlan? {
        if let warning = request.content.warning { return smallWarning(warning, request) }
        for scale in request.scales {
            if let plan = small(request, scale: scale, isLast: scale == 1) { return plan }
        }
        return nil
    }

    /// `nil` when the number would have no room beside words of this size.
    private static func small(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        let hasMark = content.weather != nil
        let type = WidgetType(size: 13, line: 16, weight: .semibold).scaled(scale)
        guard let words = smallWords(content, type: type, width: width, isLast: isLast) else { return nil }

        let above = (hasMark ? 13 : 17) as CGFloat
        let under: CGFloat = words.texts.count == 1 ? 42 - above : hasMark ? 29 : 14
        let rim = height - above - CGFloat(words.texts.count) * type.line - under
        let top = content.state == .noPlace ? 16 : 18 + 19 * scale
        let room = rim - top - (words.texts.count == 1 ? 16 : 13)
        guard isLast || room >= 32 else { return nil }

        var plan = WidgetPlan(size: request.size)
        plan.horizon = rim
        plan.sunnyHorizon = rim * 0.97
        if content.state != .noPlace {
            plan.addPlace(
                content.place, x: 16, y: 13,
                type: WidgetType(size: 15, line: 19, weight: .semibold, tracking: -0.02).scaled(scale),
                room: width - 32)
        }
        plan.addNumber(content, x: 16, y: top, height: max(1, room), room: width - 32)
        plan.sheets = [Sheet(frame: CGRect(x: 0, y: rim, width: width, height: height - rim), corner: 22, fall: 60)]
        // At the largest text sizes he makes room first.
        let share: CGFloat = request.typeSize.isAccessibilitySize ? 0.7 : 1
        let frog = min(112, width * 0.66) * share
        plan.frog = Frog(x: width - frog - 6, rim: rim, width: frog)
        if content.weather != nil || content.state == .asleep && request.isFlat {
            plan.keepFrogOffNumber(isFlat: request.isFlat)
        }
        plan.add(words.texts, x: 16, y: rim + above, type: words.type, ink: .ink)
        plan.addMark(content, x: 16, y: height - 24, height: 11, ink: .ink, sample: .after)
        return plan
    }

    private static func smallWords(
        _ content: WidgetContent, type: WidgetType, width: CGFloat, isLast: Bool
    ) -> (texts: [String], type: WidgetType)? {
        func lines(_ text: String) -> (texts: [String], type: WidgetType)? {
            // A little smaller on one line is better than two.
            let single = shrunk(type, text, to: width - 30, least: 12 / 13)
            if single.width(of: text) <= width - 30 { return ([text], single) }
            return type.fitted(
                text.keepingShortWords, width: width - 28, most: 2, least: isLast ? WidgetType.smallest : type.size)
        }
        switch content.state {
        case .noPlace:
            let text = content.request.title
            return lines(text) ?? (isLast ? ([text], type) : nil)
        case .asleep:
            let text = WidgetWords.unavailable
            return lines(text) ?? (isLast ? (type.lines(of: text, width: width - 28), type) : nil)
        case .weather(let weather):
            let choice = WidgetLine.choice(for: .small, sentences: weather.sentences, hasRange: false) { choice in
                if case .sentence(let text) = choice { lines(text) != nil } else { false }
            }
            if case .sentence(let text) = choice { return lines(text) }
            // Larger letters are no reason to say less.
            guard isLast || weather.sentences.isEmpty else { return nil }
            return lines(content.condition)
                ?? ([content.condition], shrunk(type, content.condition, to: width - 28))
        }
    }

    // MARK: A warning

    /// The title is never cut. For a long one the temperature moves beside the place, then the frog goes, then the
    /// temperature and with it the sky, and last the letters get smaller. `nil` when they would get too small.
    private static func smallWarning(_ warning: WidgetContent.Warning, _ request: Request) -> WidgetPlan? {
        let width = request.size.width, height = request.size.height
        let foot = height - 28
        var title = WidgetType(size: 13, line: 15, weight: .bold)
        let details = WidgetType(size: 11, line: 13)
        // On one line beside the sign, or on two low ones, so that the agency has room too.
        if warning.isOurs {
            title = shrunk(title, warning.title, to: width - 50)
            title.line = (title.size * 1.18).rounded()
        }

        func plan(rim: CGFloat, above: CGFloat, scale: CGFloat, frog: CGFloat?) -> WidgetPlan? {
            var plan = WidgetPlan(size: request.size)
            let end = plan.add(
                warning, x: 16, y: rim + above, width: width - 30, title: title.scaled(scale),
                details: details.scaled(scale))
            guard end <= foot else { return nil }
            plan.horizon = rim
            plan.sunnyHorizon = rim * 0.97
            plan.sheets = [Sheet(
                frame: CGRect(x: 0, y: rim, width: width, height: height - rim), corner: 22, fall: 60, isWarning: true)]
            plan.frog = frog.map { Frog(x: width - $0 - 6, rim: rim, width: $0) }
            plan.addMark(request.content, x: 16, y: height - 24, height: 11, ink: .onWarning, sample: .after)
            return plan
        }
        let place = WidgetType(size: 15, line: 19, weight: .semibold, tracking: -0.02)

        if !request.isFlat, height >= 168, request.typeSize.widgetScale == 1,
           var plan = plan(rim: height - 100, above: 11, scale: 1, frog: min(112, width * 0.66)) {
            plan.addPlace(request.content.place, x: 16, y: 13, type: place, room: width - 32)
            plan.addNumber(request.content, x: 16, y: 37, height: plan.horizon - 37 - 13, room: width - 32)
            return plan
        }
        let isLarge = request.typeSize.isAccessibilitySize
        for (rim, y, frog) in [(52.0, 10.0, isLarge ? 63 : 90 as CGFloat?), (36, 10, nil)] {
            // The letters grow only while the frog keeps his place.
            for scale in frog == nil ? [1] : request.scales {
                guard var plan = plan(rim: rim, above: 9, scale: scale, frog: frog) else { continue }
                plan.addPlaceAndTemperature(request.content, y: y, type: place, width: width)
                return plan
            }
        }
        return whole(warning, request)
    }

    /// The place and the temperature beside it, small.
    private mutating func addPlaceAndTemperature(
        _ content: WidgetContent, y: CGFloat, type: WidgetType, width: CGFloat
    ) {
        guard let temperature = content.weather?.temperature else { return }
        var bold = type
        bold.weight = .bold
        bold.tracking = -0.01
        let room = width - 32 - 6 - bold.width(of: temperature)
        let end = addPlace(content.place, x: 16, y: y, type: type, room: room)
        lines.append(Line(text: temperature, type: bold, ink: .sky, x: end + 6, y: y))
    }

    /// The warning has the whole widget. Its place stays for as long as there is room for it, for a warning says
    /// little without. `nil` when there is not enough for the warning alone, and for our own words, which always leave
    /// room for the place.
    static func whole(_ warning: WidgetContent.Warning, _ request: Request) -> WidgetPlan? {
        if warning.isOurs { return nil }
        let width = request.size.width, height = request.size.height
        let choices: [(size: CGFloat, hasPlace: Bool)] =
            [(13, true), (12, true), (11, true), (13, false), (12, false), (11, false)]
        for choice in choices {
            var plan = WidgetPlan(size: request.size)
            plan.horizon = height
            plan.sheets = [
                Sheet(frame: CGRect(origin: .zero, size: request.size), corner: 0, fall: 60, isWarning: true),
            ]
            var y: CGFloat = 12
            if choice.hasPlace {
                plan.addPlace(
                    request.content.place, x: 16, y: y, type: WidgetType(size: 11, line: 14, weight: .semibold),
                    room: width - 32, ink: .onWarning)
                y += 16
            }
            let end = plan.add(
                warning, x: 16, y: y, width: width - 30,
                title: WidgetType(size: choice.size, line: (choice.size * 1.18).rounded(), weight: .bold),
                details: WidgetType(size: min(11, choice.size), line: min(13, (choice.size * 1.18).rounded())))
            plan.addMark(request.content, x: 16, y: height - 24, height: 11, ink: .onWarning, sample: .after)
            if end <= height - 27 { return plan }
        }
        return nil
    }
}
