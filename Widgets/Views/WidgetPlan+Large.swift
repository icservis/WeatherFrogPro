import SwiftUI
import WeatherFrogKit

extension WidgetPlan {
    static func large(_ request: Request) -> WidgetPlan? {
        for scale in request.scales {
            if let plan = large(request, scale: scale, isLast: scale == 1) { return plan }
        }
        return nil
    }

    private static let largeFrog: CGFloat = 176
    /// The search field, and the words of the frog who sleeps.
    private static let largeWords = WidgetType(size: 17, line: 22, weight: .semibold)

    private static func large(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        var plan = WidgetPlan(size: request.size)
        let place = WidgetType(size: 17, line: 21, weight: .semibold, tracking: -0.02).scaled(scale)
        let markX = width - 16 - 16 * Mark.ratio
        let frogX = width - largeFrog - 7

        func ground(rim: CGFloat, horizon: CGFloat) {
            plan.horizon = horizon
            plan.sunnyHorizon = rim
            plan.sheets = [
                Sheet(frame: CGRect(x: 0, y: rim, width: width, height: height - rim), corner: 26, fall: 120),
            ]
            plan.frog = Frog(x: frogX, rim: rim, width: largeFrog)
        }

        switch content.state {
        case .noPlace:
            let rim = (70 + height * 0.42 + 18).rounded()
            ground(rim: rim, horizon: rim * 1.16)
            let title = WidgetType(size: 17, line: 21, weight: .semibold).scaled(scale)
            let texts = title.lines(
                of: content.isRemoved ? content.request.title : content.request.sentence, width: width - 32)
            guard plan.add(texts, x: 16, y: 16, type: title, ink: .sky) <= 66 || isLast else { return nil }
            plan.addNumber(content, x: 16, y: 70, height: height * 0.42, room: 160)
            if content.isRemoved {
                let words = largeWords.scaled(scale)
                let texts = words.lines(of: content.request.sentence, width: width - 32)
                return plan.add(texts, x: 16, y: rim + 32, type: words, ink: .ink) <= height - 10 || isLast ? plan : nil
            }
            plan.field = CGRect(x: 16, y: rim + 38, width: width - 32, height: 44)
            plan.symbols.append(Symbol(
                name: "magnifyingglass", size: 17, middle: CGPoint(x: 43, y: rim + 60), ink: .ink2))
            var search = Self.largeWords.scaled(min(scale, 1.4))
            search.weight = .medium
            plan.lines.append(Line(
                text: content.request.title, type: search, ink: .ink, x: 62, y: rim + 60 - search.line / 2))
            return plan
        case .asleep:
            let numberHeight = height * (request.isFlat ? 0.4 : 0.52)
            let top = 25 + 21 * scale
            let rim = (top + numberHeight + (request.isFlat ? 48 : 18)).rounded()
            ground(rim: rim, horizon: rim * 1.16)
            plan.addPlace(content.place, x: 16, y: 13, type: place, room: width - 32)
            plan.addNumber(content, x: 16, y: top, height: numberHeight, room: width - 32)
            let words = largeWords.scaled(scale)
            let texts = words.lines(of: WidgetWords.unavailable, width: width - 32)
            let foot = plan.add(texts, x: 16, y: rim + 32, type: words, ink: .ink)
            guard foot <= height - 10 || isLast else { return nil }
            return plan
        case .weather(let weather):
            let isLargeText = request.typeSize.isAccessibilitySize
            let type = WidgetType(size: 15, line: 19).scaled(scale)
            guard let words = largeWords(
                weather, content, type: type, width: width - 32, most: request.typeSize.widgetScale > 1 ? 2 : 1,
                isLast: isLast)
            else { return nil }
            let upper = 14 + 21 * scale
            let top = upper + CGFloat(words.texts.count) * type.line + 10
            let numberHeight: CGFloat = content.warning == nil ? 66 : height < 360 ? 42 : 58
            let rim = (top + numberHeight + 18).rounded()
            ground(rim: rim, horizon: rim * (weather.scenery.backdrop == .frost ? 1.22 : 1.16))

            // The word is as long as it can be beside the whole name, which gives way only to the shortest.
            let name = min(place.width(of: content.place), markX - 28)
            let room = markX - 34 - name
            plan.addMark(content, x: markX, y: 15, height: 16, ink: .sky, sample: .before, room: room)
            let word = content.markWord(in: room).map { $0.width + 6 } ?? 0
            plan.addPlace(content.place, x: 16, y: 13, type: place, room: markX - 28 - word)
            plan.add(words.texts, x: 16, y: upper, type: words.type, ink: .sky)
            plan.addNumber(
                content, x: 16, y: top, height: numberHeight - (request.isFlat ? 10 : 0),
                room: frogX + 0.26 * largeFrog - 86)
            if let number = plan.number {
                let beside = max(number.figure.degree.minX + 2, number.figure.digits + 10)
                plan.addRange(
                    weather, x: 16 + beside, y: top + number.figure.height * 0.5 - 13, size: 15 * min(scale, 1.3),
                    ink: .range, isStacked: true)
            }
            plan.keepFrogOffNumber(isFlat: request.isFlat)

            if let warning = content.warning {
                return plan.withLargeWarning(warning, weather, request, rim: rim, scale: scale, isLast: isLast)
            }
            let hours = HoursPlan.height(isWet: weather.hours.isWet, scale: scale)
            plan.addStrips(weather, request, from: rim + 14, hours: hours, scale: scale)
            let days = plan.days?.banks.count ?? 0
            // For large letters the days fall away first.
            return isLast || days >= min(isLargeText ? 1 : 3, weather.days.count) ? plan : nil
        }
    }

    private static func largeWords(
        _ weather: WidgetWeather, _ content: WidgetContent, type: WidgetType, width: CGFloat, most: Int, isLast: Bool
    ) -> (texts: [String], type: WidgetType)? {
        func lines(_ text: String) -> (texts: [String], type: WidgetType)? {
            let single = shrunk(type, text, to: width)
            if single.width(of: text) <= width { return ([text], single) }
            let texts = type.lines(of: text.keepingShortWords, width: width)
            return texts.count <= most ? (texts, type) : nil
        }
        // Whatever fits at the drawn size is said, and is a reason for smaller letters.
        let choice = WidgetLine.choice(for: .large, sentences: weather.sentences, hasRange: false) { choice in
            if case .sentence(let text) = choice { lines(text) != nil } else { false }
        }
        if case .sentence(let text) = choice, isLast || text.count >= weather.sentences.joined(separator: " ").count {
            return lines(text)
        }
        guard isLast || weather.sentences.isEmpty else { return nil }
        return ([content.condition], shrunk(type, content.condition, to: width))
    }

    /// The hours and under them the days that have room.
    private mutating func addStrips(
        _ weather: WidgetWeather, _ request: Request, from y: CGFloat, hours: CGFloat, scale: CGFloat,
        days most: Int = 5, row: CGFloat = DaysPlan.row
    ) {
        let isLargeText = request.typeSize.isAccessibilitySize
        self.hours = HoursPlan(
            weather.hours, frame: CGRect(x: 8, y: y, width: size.width - 16, height: hours),
            columns: isLargeText ? 4 : 7, scale: scale, now: WidgetWords.now)
        let top = y + hours + 6
        let room = size.height - top - 8
        let count = min(most, isLargeText ? 3 : 5, weather.days.count, Int(max(0, room) / (DaysPlan.leastRow * scale)))
        guard count > 0 else { return }
        days = DaysPlan(
            Array(weather.days.prefix(count)), y: top, width: size.width, row: min(row * scale, room / CGFloat(count)),
            scale: scale)
    }

    // MARK: A warning

    /// The orange sheet is as high as its words need. What comes after them, first the days and then the hours,
    /// goes when there is no room left. Before that the hours get lower.
    private func withLargeWarning(
        _ warning: WidgetContent.Warning, _ weather: WidgetWeather, _ request: Request, rim: CGFloat, scale: CGFloat,
        isLast: Bool
    ) -> WidgetPlan? {
        let sizes: [(title: WidgetType, details: WidgetType)] = [
            (WidgetType(size: 15, line: 19, weight: .bold).scaled(scale), WidgetType(size: 13, line: 17).scaled(scale)),
            (WidgetType(size: 13, line: 15, weight: .bold), WidgetType(size: 11, line: 13)),
        ]
        func choice(_ size: (title: WidgetType, details: WidgetType), leastHours: CGFloat?) -> WidgetPlan? {
            var plan = self
            let width = plan.size.width, height = plan.size.height
            let end = plan.add(
                warning, x: 16, y: rim + 17, width: width - 32, title: size.title, details: size.details)
            plan.sheets = [Sheet(
                frame: CGRect(x: 0, y: rim, width: width, height: height - rim), corner: 26, fall: 60, isWarning: true)]
            guard let leastHours else { return end <= height - 8 ? plan : nil }
            let second = (end + 11).rounded()
            let hours = min(100 * scale, height - second - 10)
            guard hours >= leastHours else { return nil }
            plan.sheets.append(Sheet(
                frame: CGRect(x: 0, y: second, width: width, height: height - second), corner: 26, fall: 60))
            plan.addStrips(weather, request, from: second + 6, hours: hours, scale: scale, row: 25)
            return plan
        }
        if !isLast { return choice(sizes[0], leastHours: 100 * scale) }
        let least = HoursPlan.least(isWet: weather.hours.isWet)
        return choice(sizes[0], leastHours: least) ?? choice(sizes[1], leastHours: least)
            ?? choice(sizes[0], leastHours: nil) ?? choice(sizes[1], leastHours: nil)
            ?? Self.whole(warning, request)
    }
}
