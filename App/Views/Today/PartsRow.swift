import SwiftUI
import WeatherFrogKit

/// Morning, day and evening: the next three from now on, or those of another day that is swiped into view.
struct PartsRow: View {
    let hours: [HourForecast]
    let now: Date
    /// The day in view, or `nil` for the next three.
    let day: Date?
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let parts = Self.parts(hours: hours, day: day, timeZone: timeZone, now: now)
        let today = Self.today(now: now, timeZone: timeZone)
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(parts) { part in
                    PartView(
                        part: part.part, day: part.day == today ? nil : dayName(part), hasDayLine: false,
                        palette: palette, format: format)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Stage.margin)
        } else {
            OneTextSize {
                Thirds {
                    ForEach(parts) { part in
                        // Named once, over the first part of that day.
                        let isNews = part.day != today && part.id == parts.first { $0.day == part.day }?.id
                        PartView(
                            part: part.part, day: isNews ? dayName(part) : nil,
                            hasDayLine: Self.hasDayLine(parts, today), palette: palette, format: format)
                    }
                }
            }
            .padding(.horizontal, Stage.margin)
        }
    }

    /// The day after today is "Tomorrow" among the next parts, and has its name in the strip above once swiped there.
    private func dayName(_ part: UpcomingPart) -> String {
        day == nil
            ? DayName.following(part.day, now: now, timeZone: timeZone)
            : WeekdayName.text(part.day, timeZone: timeZone)
    }

    static func parts(hours: [HourForecast], day: Date?, timeZone: TimeZone, now: Date) -> [UpcomingPart] {
        guard let day else { return UpcomingPart.next(hours: hours, timeZone: timeZone, now: now) }
        // More than the forecast can have.
        return UpcomingPart.next(99, hours: hours, timeZone: timeZone, now: now).filter { $0.day == day }
    }

    static func hasDayLine(_ parts: [UpcomingPart], _ today: Date) -> Bool {
        parts.contains { $0.day != today }
    }

    static func today(now: Date, timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.startOfDay(for: now)
    }
}

/// Always thirds of the width, also with less than three parts left of a day. As wide as it wants to be, its
/// widest part fits a third.
private struct Thirds: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 3 * (subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0)
        let third = ProposedViewSize(width: width / 3, height: nil)
        return CGSize(width: width, height: subviews.map { $0.sizeThatFits(third).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let third = ProposedViewSize(width: bounds.width / 3, height: nil)
        for (index, part) in subviews.enumerated() {
            part.place(
                at: CGPoint(x: bounds.minX + CGFloat(index) * bounds.width / 3, y: bounds.minY), proposal: third)
        }
    }
}

private struct PartView: View {
    let part: DayPart
    let day: String?
    /// A neighbour is named, so an unnamed part leaves the line free.
    let hasDayLine: Bool
    let palette: Palette
    let format: WeatherFormat

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var size = 30

    var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        VStack(alignment: .leading, spacing: 0) {
            if hasDayLine {
                Text(verbatim: day ?? " ")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.bottom, 1.5)
                    .accessibilityHidden(day == nil)
            }
            Text(title(isLarge: isLarge))
                .font(.subheadline)
                .foregroundStyle(Color(palette.ink2))
                // A second line in one of the thirds would push its temperature under the others.
                .lineLimit(isLarge ? nil : 1)
                .minimumScaleFactor(isLarge ? 1 : 0.7)
            HStack(spacing: isLarge ? 14 : 7) {
                Text(verbatim: format.temperature(part.temperature))
                    .font(isLarge ? .title : .system(size: size))
                    .tracking(-0.03 * size)
                    // Or the ring would go to a line of its own.
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel(format.spokenTemperature(part.temperature))
                WeatherSymbol(name: part.symbolName, palette: palette)
                    .sized(size * 0.6)
                    .accessibilityLabel(Text(part.condition.name))
            }
            .frame(minHeight: 38)
            .padding(.top, 1)
        }
        // Air before the next part.
        .padding(.trailing, isLarge ? 0 : 6)
        .foregroundStyle(Color(palette.ink))
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func title(isLarge: Bool) -> AttributedString {
        var name = String(localized: part.name.title)
        if isLarge, let day { name = "\(day), \(name.lowercased())" }
        var title = AttributedString(name)
        if part.showsChance {
            var chance = AttributedString(format.percent(part.precipitationChance))
            chance.font = .subheadline.weight(.semibold)
            chance.foregroundColor = Color(palette.blue)
            title += AttributedString(" ") + chance
        }
        return title
    }
}
