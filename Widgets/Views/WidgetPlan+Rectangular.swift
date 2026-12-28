import SwiftUI
import WeatherFrogKit

/// The wide widget of the Lock Screen, in one colour and without a ground.
extension WidgetPlan {
    static func rectangular(_ request: Request) -> WidgetPlan? {
        if let warning = request.content.warning { return rectangularWarning(warning, request) }
        for scale in request.scales {
            if let plan = rectangular(request, scale: scale, isLast: scale == 1) { return plan }
        }
        return nil
    }

    /// Under this height the drawing has no room for a number of 20 points. The system asks for 72 points and more
    /// on most phones, but keeps a margin of 7 at every side whatever the widget says.
    private static let leastDrawn: CGFloat = 71

    private static func rectangular(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        request.size.height < leastDrawn
            ? low(request, scale: scale, isLast: isLast) : drawn(request, scale: scale, isLast: isLast)
    }

    /// As drawn: the place, the number and the frog on the rim, and one line under it.
    private static func drawn(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        var plan = WidgetPlan(size: request.size)
        let type = WidgetType(size: 14, line: 17).scaled(scale)
        let rim = height - 10 - 17 * scale
        let top = content.state == .noPlace ? 4 : 3 + 17 * scale
        let numberHeight = rim - top - (content.state == .noPlace ? 5 : 4)
        guard isLast || numberHeight >= 21 else { return nil }

        plan.ledge = Ledge(y: rim, fall: 27)
        plan.frog = Frog(x: width - 93, rim: rim, width: 92)
        if content.state != .noPlace {
            var name = type
            name.weight = .semibold
            name.tracking = -0.02
            plan.addPlace(content.place, x: 1, y: 0, type: name, room: width - (content.weather == nil ? 4 : 67))
        }
        plan.addMark(content, x: width - 61, y: 3, height: 11, ink: .sky, sample: .below)
        plan.addNumber(content, x: 1, y: top, height: numberHeight, room: 74)
        return plan.addFoot(content, y: rim + 9, type: type, isLast: isLast) ? plan : nil
    }

    /// The same parts in less height: number, mark and frog over the rim, and all words under it. So the number
    /// gets the height of the place's line, and a long name the whole width.
    private static func low(_ request: Request, scale: CGFloat, isLast: Bool) -> WidgetPlan? {
        let content = request.content, width = request.size.width, height = request.size.height
        let hasPlace = content.state != .noPlace
        var plan = WidgetPlan(size: request.size)
        // From 137 x 52, the smallest phone's without a margin of 8, upwards.
        let more = max(0, height - 52)
        let type = hasPlace
            ? WidgetType(size: min(14, 12 + more / 6), line: 12.5 + more * 0.15).scaled(scale)
            : WidgetType(size: 14, line: 16).scaled(scale)
        // His fingers hang into this gap.
        let gap = hasPlace ? 2.5 + more / 6 : 6.5
        // The lines are so close that a "y" hangs a point out of the last one.
        let foot = height - 1
        let rim = foot - (hasPlace ? 2 : 1) * type.line - gap
        let numberHeight = rim - 3.5
        guard isLast || numberHeight >= max(20, type.size * 1.5) else { return nil }

        plan.ledge = Ledge(y: rim, fall: gap + 1.5)
        // Up to the mark, and as large without one, so that he does not jump when the forecast ends.
        let head = hasPlace ? rim - 12 : rim
        let frogWidth = min(92, head / Stage.frogChin * Stage.frogPicture.width)
        plan.frog = Frog(x: width - 1 - frogWidth, rim: rim, width: frogWidth)
        plan.addNumber(content, x: 1, y: 0.5, height: numberHeight, room: 74)
        if hasPlace {
            var name = type
            name.weight = .semibold
            name.tracking = -0.02
            let y = rim + gap
            let room = width - 8 - min(name.width(of: content.place), width - 2)
            let word = content.markWord(in: room).map { $0.width + 6 } ?? 0
            plan.addPlace(content.place, x: 1, y: y, type: name, room: width - 2 - word)
            plan.addMark(
                content, x: width - 61, y: 0, height: 11, ink: .sky,
                sample: .at(CGPoint(x: width - 1, y: y + name.line / 2 + 0.5)), room: room)
        }
        return plan.addFoot(content, y: foot - type.line, type: type, isLast: isLast) ? plan : nil
    }

    /// The last line. `false` when larger letters would say less than smaller ones.
    private mutating func addFoot(_ content: WidgetContent, y: CGFloat, type: WidgetType, isLast: Bool) -> Bool {
        let room = size.width - 2
        guard let weather = content.weather else {
            let text = content.state == .noPlace ? content.request.title : WidgetWords.noForecast
            lines.append(Line(text: text, type: Self.shrunk(type, text, to: room), ink: .sky, x: 1, y: y))
            return true
        }
        var bold = type
        bold.weight = .semibold
        var trial = self
        let start = 1 + bold.width(of: content.condition) + 9
        let end = trial.addRange(
            weather, x: start, y: y, size: type.size, line: type.line, ink: .sky, isStacked: false)
        let choice = WidgetLine.choice(
            for: .rectangular, sentences: weather.sentences, hasRange: weather.high != nil
        ) { choice in
            switch choice {
            case .sentence(let text):
                type.sized(max(WidgetType.smallest, type.size * 13 / 14)).width(of: text) <= room
            case .nameWithRange: end <= size.width - 1
            case .name: true
            }
        }
        switch choice {
        case .sentence(let text):
            lines.append(Line(text: text, type: Self.shrunk(type, text, to: room), ink: .sky, x: 1, y: y))
        case .nameWithRange, .name:
            // Larger letters are no reason to say less.
            guard isLast || weather.sentences.isEmpty else { return false }
            let name = Line(
                text: content.condition, type: Self.shrunk(bold, content.condition, to: room), ink: .sky, x: 1, y: y)
            lines.append(name)
            if choice == .nameWithRange {
                addRange(
                    weather, x: name.frame.maxX + 9, y: y, size: type.size, line: type.line, ink: .sky,
                    isStacked: false)
            }
        }
        return true
    }

    /// The warning alone, and under our own words the place. The mark stands beside the severity or the agency,
    /// wherever there is room. `nil` when the letters would get too small.
    private static func rectangularWarning(_ warning: WidgetContent.Warning, _ request: Request) -> WidgetPlan? {
        // Where the drawing has room, the mark is in its place there, even if another would allow larger letters.
        if request.size.height >= leastDrawn, let drawn = rectangularWarning(warning, request, isDrawn: true) {
            return drawn
        }
        return rectangularWarning(warning, request, isDrawn: false)
    }

    private static func rectangularWarning(
        _ warning: WidgetContent.Warning, _ request: Request, isDrawn: Bool
    ) -> WidgetPlan? {
        let width = request.size.width, height = request.size.height
        let sizes: [(title: CGFloat, details: CGFloat, isTight: Bool)] =
            request.scales.dropLast().map { (14 * $0, 12 * $0, false) }
            + [(14, 12, false), (14, 11, false), (13, 11, false), (12, 11, false), (11, 11, false), (11, 11, true)]
        for size in sizes where !(isDrawn && size.isTight) {
            var plan = WidgetPlan(size: request.size)
            func line(_ size: CGFloat) -> CGFloat { (size * 1.2).rounded() }
            // Capitals and what hangs from the line above still pass each other.
            func tight(_ size: CGFloat) -> CGFloat { size * 1.13 }
            let details = WidgetType(
                size: size.details,
                line: size.isTight ? tight(size.details) : size.details == 12 ? 15 : line(size.details))
            var foot = plan.add(
                warning, x: 1, y: size.title > 11 ? 1 : 0, width: width - 2,
                title: WidgetType(
                    size: size.title, line: size.isTight ? tight(size.title) : line(size.title), weight: .bold),
                details: details, gap: size.isTight ? 1 : 3)
            if warning.isOurs {
                // In the ink of the warning, or it would count as the word "Sample".
                plan.addPlace(request.content.place, x: 1, y: foot, type: details, room: width - 2, ink: .onWarning)
                foot += details.line
            }
            var end = foot
            let words = plan
            let beside = plan.lines.filter { $0.type == details }
            let short = request.content.markWord().map { $0.width + 4 } ?? 0
            let word = request.content.markWord(in: 11 * Mark.ratio + MarkWord.overhang).map { $0.width + 4 } ?? 0
            if let line = beside.first(where: { $0.frame.maxX < width - 65 - short }) {
                plan.addMark(
                    request.content, x: width - 61, y: line.frame.midY - 5.5, height: 11, ink: .sky, sample: .before)
            } else if let index = beside.firstIndex(where: { $0.frame.maxX < width - 65 }),
                      beside.dropFirst(index + 1).first.map({ $0.frame.maxX < width - max(45, word + 1) }) ?? true {
                let y = beside[index].frame.midY - 5.5
                plan.addMark(request.content, x: width - 61, y: y, height: 11, ink: .sky, sample: .below)
                end = max(end, y + 25)
            } else {
                plan.addMark(request.content, x: width - 61, y: end + 1, height: 11, ink: .sky, sample: .before)
                // The symbol before a time reaches a little lower than the mark.
                end += plan.clocks.isEmpty ? 12 : 13
            }
            let fits = end <= height && (isDrawn || plan.isMarkClear(of: words.lines.map(\.letters)))
            if !fits, !isDrawn, foot <= height, let other = words.withMarkInAGap(request.content) {
                return other
            }
            if fits { return plan }
        }
        return nil
    }

    /// The mark at the end of any line that is short enough, also of the title, before the letters get smaller.
    /// What is left of the height goes to the lines around it.
    private func withMarkInAGap(_ content: WidgetContent) -> WidgetPlan? {
        let letters = lines.map(\.letters)
        let left = size.height - (lines.map(\.frame.maxY).max() ?? 0)
        for air in stride(from: 0, through: max(0, left), by: 0.5) {
            for index in lines.indices.reversed() {
                let shifts = lines.indices.map { $0 < index ? 0 : $0 > index ? air : index == 0 ? 0 : air / 2 }
                var spread = self
                for (line, shift) in shifts.enumerated() { spread.lines[line].y += shift }
                let ink = zip(letters, shifts).map { row, shift in row.map { $0.offsetBy(dx: 0, dy: shift) } }
                let middle = spread.lines[index].frame.midY
                let others = spread.lines.map(\.frame.midY).reversed().filter { abs($0 - middle) > 11 }
                // What hangs from the line above needs more room than the capitals below.
                let drops: [CGFloat] = [0, 0.5, 1]
                let words = [.before] + (content.markWord() == nil ? [] : others).flatMap { middle in
                    drops.map { SampleWord.at(CGPoint(x: size.width - 1, y: middle + $0)) }
                }
                for drop in drops {
                    for word in words {
                        var plan = spread
                        plan.addMark(
                            content, x: size.width - 61, y: middle - 5.5 + drop, height: 11, ink: .sky, sample: word)
                        if plan.isMarkClear(of: ink) { return plan }
                    }
                }
            }
        }
        return nil
    }

    /// Whether the mark and the word beside it are inside the frame and touch neither a letter nor each other, given
    /// the letters of all lines before them.
    private func isMarkClear(of letters: [[CGRect]]) -> Bool {
        guard let mark else { return true }
        let frame = CGRect(x: mark.x, y: mark.y, width: mark.width, height: mark.height)
        let sample = lines.dropFirst(letters.count).flatMap(\.letters) + clocks
        let whole = CGRect(origin: .zero, size: size)
        // Drawing moves a line to the next pixel, so less would look like touching.
        let spaces = ([frame] + sample).map { $0.insetBy(dx: -3, dy: -0.75) }
        // A tenth of a point of the "p" outside cannot be seen.
        return whole.contains(frame) && sample.allSatisfy(whole.insetBy(dx: 0, dy: -0.25).contains)
            && !sample.contains { $0.intersects(spaces[0]) }
            && !letters.contains { $0.contains { letter in spaces.contains { $0.intersects(letter) } } }
    }
}

private extension WidgetPlan.Line {
    var letters: [CGRect] { type.letters(of: text, in: frame) }
}
