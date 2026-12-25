import SwiftUI
import WeatherFrogKit
import WidgetKit

/// The line of the next hours, in the colours of their warmth, with a light under it.
struct WidgetWarmthLine: View {
    let hours: HoursPlan
    let look: WidgetLook

    var body: some View {
        if let first = hours.points.first, let last = hours.points.last {
            let line = Path.flow(hours.points)
            Canvas { context, _ in
                let colors = GraphicsContext.Shading.linearGradient(
                    Gradient(stops: hours.stops.map { .init(color: look.warmth($0.celsius), location: $0.share) }),
                    startPoint: CGPoint(x: first.x, y: 0), endPoint: CGPoint(x: last.x, y: 0))
                context.drawLayer { layer in
                    var area = line
                    area.addLine(to: CGPoint(x: last.x, y: hours.base))
                    area.addLine(to: CGPoint(x: first.x, y: hours.base))
                    area.closeSubpath()
                    layer.fill(area, with: colors)
                    // The colours run across, the light fades downwards.
                    layer.blendMode = .destinationIn
                    // Beyond the edges, or a hairline of the full colour stays there.
                    layer.fill(Path(area.boundingRect.insetBy(dx: -1, dy: -1)), with: .linearGradient(
                        Gradient(colors: [.white.opacity(look.isFlat ? 0.16 : 0.3), .white.opacity(0)]),
                        startPoint: CGPoint(x: 0, y: hours.top), endPoint: CGPoint(x: 0, y: hours.base)))
                }
                context.stroke(line, with: colors, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
            }
            .widgetAccentable()
            Circle()
                .fill(look.isFlat ? .white : look.warmth(hours.stops.first?.celsius ?? 0))
                .frame(width: 10, height: 10)
                .overlay {
                    if !look.isFlat { Circle().stroke(Color(look.palette.paper), lineWidth: 2.5) }
                }
                .offset(x: first.x - 5, y: first.y - 5)
        }
    }
}

/// The next days: the low is its left bank, the high its right one.
struct WidgetRiver: View {
    let days: DaysPlan
    let look: WidgetLook

    var body: some View {
        let width = max(1, days.right - days.left)
        shape
            .applying(CGAffineTransform(translationX: -days.left, y: 0))
            .fill(LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing))
            .frame(width: width, height: days.foot)
            .widgetAccentable()
            .offset(x: days.left)
    }

    private var stops: [Gradient.Stop] {
        (0...8).map { index in
            let share = Double(index) / 8
            let color = look.isFlat
                ? look.accent.opacity(0.35 + 0.65 * share)
                : look.warmth(days.coldest + (days.warmest - days.coldest) * share)
            return .init(color: color, location: share)
        }
    }

    private var shape: Path {
        var path = Path()
        guard let first = days.banks.first, let last = days.banks.last else { return path }
        let radius = min(8, (first.high - first.low) / 2, (last.high - last.low) / 2)
        path.move(to: CGPoint(x: first.low, y: days.top + radius))
        path.addQuadCurve(
            to: CGPoint(x: first.low + radius, y: days.top), control: CGPoint(x: first.low, y: days.top))
        path.addLine(to: CGPoint(x: first.high - radius, y: days.top))
        path.addQuadCurve(
            to: CGPoint(x: first.high, y: days.top + radius), control: CGPoint(x: first.high, y: days.top))
        path.addLine(to: CGPoint(x: first.high, y: first.y))
        Self.follow(days.banks.map { CGPoint(x: $0.high, y: $0.y) }, in: &path)
        path.addLine(to: CGPoint(x: last.high, y: days.foot - radius))
        path.addQuadCurve(
            to: CGPoint(x: last.high - radius, y: days.foot), control: CGPoint(x: last.high, y: days.foot))
        path.addLine(to: CGPoint(x: last.low + radius, y: days.foot))
        path.addQuadCurve(
            to: CGPoint(x: last.low, y: days.foot - radius), control: CGPoint(x: last.low, y: days.foot))
        path.addLine(to: CGPoint(x: last.low, y: last.y))
        Self.follow(days.banks.reversed().map { CGPoint(x: $0.low, y: $0.y) }, in: &path)
        path.closeSubpath()
        return path
    }

    private static func follow(_ bank: [CGPoint], in path: inout Path) {
        for (from, to) in zip(bank, bank.dropFirst()) {
            let middle = (from.y + to.y) / 2
            path.addCurve(
                to: to, control1: CGPoint(x: from.x, y: middle), control2: CGPoint(x: to.x, y: middle))
        }
    }
}

private extension Path {
    /// A smooth line through all points that never swings beyond them.
    static func flow(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        func slope(_ from: CGPoint, _ to: CGPoint) -> CGFloat { (to.y - from.y) / max(0.01, to.x - from.x) }
        let slopes = points.indices.map { index -> CGFloat in
            guard index > 0, index < points.count - 1 else { return 0 }
            let before = slope(points[index - 1], points[index]), after = slope(points[index], points[index + 1])
            return before * after <= 0 ? 0 : 2 * before * after / (before + after)
        }
        for index in points.indices.dropFirst() {
            let from = points[index - 1], to = points[index]
            let third = (to.x - from.x) / 3
            path.addCurve(
                to: to, control1: CGPoint(x: from.x + third, y: from.y + slopes[index - 1] * third),
                control2: CGPoint(x: to.x - third, y: to.y - slopes[index] * third))
        }
        return path
    }
}
