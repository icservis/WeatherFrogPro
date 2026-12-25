import SwiftUI
import WeatherFrogKit

/// The wide widget of the Lock Screen, in one colour and without a ground.
extension WidgetPlan {
    static func rectangular(_ request: Request) -> WidgetPlan {
        if let warning = request.content.warning { return rectangularWarning(warning, request) }
        for scale in request.scales {
            if let plan = rectangular(request, scale: scale, isLast: scale == 1) { return plan }
        }
        return WidgetPlan(size: request.size)
    }

    private static func rectangular(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        var plan = WidgetPlan(size: request.size)
        let type = WidgetType(size: 14, line: 17).scaled(scale)
        var bold = type
        bold.weight = .semibold
        let rim = height - 10 - 17 * scale
        let top = content.state == .noPlace ? 4 : 3 + 17 * scale
        let numberHeight = rim - top - (content.state == .noPlace ? 5 : 4)
        guard isLast || numberHeight >= 21 else { return nil }

        plan.ledge = rim
        plan.frog = Frog(x: width - 93, rim: rim, width: 92)
        if content.state != .noPlace {
            var name = bold
            name.tracking = -0.02
            plan.addPlace(content.place, x: 1, y: 0, type: name, room: width - (content.weather == nil ? 4 : 67))
        }
        plan.addMark(content, x: width - 61, y: 3, height: 11, ink: .sky, sample: .below)
        plan.addNumber(content, x: 1, y: top, height: numberHeight, room: 74)

        let y = rim + 9
        guard let weather = content.weather else {
            let text = content.state == .noPlace ? WidgetWords.findTown : WidgetWords.noForecast
            plan.lines.append(Line(text: text, type: shrunk(type, text, to: width - 2), ink: .sky, x: 1, y: y))
            return plan
        }
        func hasRoomForRange(_ plan: WidgetPlan) -> Bool {
            var trial = plan
            let start = 1 + bold.width(of: content.condition) + 9
            return trial.addRange(weather, x: start, y: y, size: type.size, ink: .sky, isStacked: false) <= width - 1
        }
        let choice = WidgetLine.choice(
            for: .rectangular, sentences: weather.sentences, hasRange: weather.high != nil
        ) { choice in
            switch choice {
            case .sentence(let text): type.sized(13 * scale).width(of: text) <= width - 2
            case .nameWithRange: hasRoomForRange(plan)
            case .name: true
            }
        }
        switch choice {
        case .sentence(let text):
            plan.lines.append(Line(text: text, type: shrunk(type, text, to: width - 2), ink: .sky, x: 1, y: y))
        case .nameWithRange, .name:
            // Larger letters are no reason to say less.
            guard isLast || weather.sentences.isEmpty else { return nil }
            let name = Line(
                text: content.condition, type: shrunk(bold, content.condition, to: width - 2), ink: .sky, x: 1, y: y)
            plan.lines.append(name)
            if choice == .nameWithRange {
                plan.addRange(weather, x: name.frame.maxX + 9, y: y, size: type.size, ink: .sky, isStacked: false)
            }
        }
        return plan
    }

    /// The warning alone. The mark stands beside the severity or the agency, wherever there is room.
    private static func rectangularWarning(_ warning: WidgetContent.Warning, _ request: Request) -> WidgetPlan {
        let width = request.size.width, height = request.size.height
        let sizes: [(title: CGFloat, details: CGFloat)] =
            request.scales.dropLast().map { (14 * $0, 12 * $0) }
            + [(14, 12), (14, 11), (13, 11), (12, 11), (11, 11)]
            // Under the least size only because nothing of a warning may be missing.
            + stride(from: 10.5, through: 6, by: -0.5).map { ($0, $0) }
        var last = WidgetPlan(size: request.size)
        for size in sizes {
            var plan = WidgetPlan(size: request.size)
            let details = WidgetType(size: size.details, line: size.details == 12 ? 15 : (size.details * 1.2).rounded())
            var end = plan.add(
                warning, x: 1, y: size.title > 11 ? 1 : 0, width: width - 2,
                title: WidgetType(size: size.title, line: (size.title * 1.2).rounded(), weight: .bold),
                details: details)
            let beside = plan.lines.filter { $0.type == details }
            let sample = request.content.source == .sample ? 44 : 0 as CGFloat
            if let line = beside.first(where: { $0.frame.maxX < width - 65 - sample }) {
                plan.addMark(
                    request.content, x: width - 61, y: line.frame.midY - 5.5, height: 11, ink: .sky, sample: .before)
            } else if let index = beside.firstIndex(where: { $0.frame.maxX < width - 65 }),
                      beside.dropFirst(index + 1).first.map({ $0.frame.maxX < width - 45 }) ?? true {
                let y = beside[index].frame.midY - 5.5
                plan.addMark(request.content, x: width - 61, y: y, height: 11, ink: .sky, sample: .below)
                end = max(end, y + 25)
            } else {
                plan.addMark(request.content, x: width - 61, y: end + 1, height: 11, ink: .sky, sample: .before)
                end += 12
            }
            last = plan
            if end <= height { break }
        }
        return last
    }
}
