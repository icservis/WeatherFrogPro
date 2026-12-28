import SwiftUI
import WeatherFrogKit

/// The coming days as one river of warmth: the lows are its left bank, the highs its right one.
/// A tapped day opens in place.
struct DaysRiver: View {
    private let forecast: Forecast
    private let timeZone: TimeZone
    private let now: Date
    private let palette: Palette
    private let format: WeatherFormat
    private let showHours: ((Date) -> Void)?
    private let reveal: ((DayStand) -> Void)?
    private let remember: ((Date?) -> Void)?

    @State private var opened: Date?
    @ScaledMetric(relativeTo: .body) private var row = 52
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - opened: the start of a day that is open from the beginning.
    ///   - showHours: goes to the hours of the day that starts at the date.
    ///   - reveal: told where a day stands that has just opened, so that the page can make room for it.
    ///   - remember: told which day is open whenever that changes.
    init(
        forecast: Forecast, timeZone: TimeZone, now: Date, palette: Palette, format: WeatherFormat,
        opened: Date? = nil, showHours: ((Date) -> Void)? = nil, reveal: ((DayStand) -> Void)? = nil,
        remember: ((Date?) -> Void)? = nil
    ) {
        self.forecast = forecast
        self.timeZone = timeZone
        self.now = now
        self.palette = palette
        self.format = format
        self.showHours = showHours
        self.reveal = reveal
        self.remember = remember
        _opened = State(initialValue: opened)
    }

    var body: some View {
        let days = ForecastDay.unbroken(
            forecast.signedDays(at: now, timeZone: timeZone, format: format), timeZone: timeZone, now: now)
        if let scale = RiverScale(days.compactMap(\.reach), text: row / 52) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(text: Text("\(days.count) days", comment: "Title over the list of the coming days."))
                    .padding(.horizontal, 20)
                if typeSize.isAccessibilitySize {
                    rows(days, scale, isStacked: true)
                } else {
                    // Large text on a narrow page leaves no room for a river between the words.
                    ViewThatFits(in: .horizontal) {
                        rows(days, scale, isStacked: false)
                            .frame(
                                minWidth: scale.leastPageWidth, idealWidth: scale.leastPageWidth, maxWidth: .infinity)
                        rows(days, scale, isStacked: true)
                    }
                }
            }
            .foregroundStyle(Color(palette.ink))
            .ignoresSidewaysStrokes()
        }
    }

    private func rows(_ days: [ForecastDay], _ scale: RiverScale, isStacked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                if let known = day.forecast, let reach = day.reach {
                    RiverDay(
                        date: day.date, day: known, forecast: forecast, timeZone: timeZone, now: now,
                        palette: palette, format: format,
                        stretch: RiverStretch(
                            scale: scale, day: reach, above: index > 0 ? days[index - 1].reach : nil,
                            below: index + 1 < days.count ? days[index + 1].reach : nil),
                        isStacked: isStacked, isOpen: opened == day.date, toggle: { toggle(day.date) },
                        showHours: showHours, reveal: reveal)
                } else {
                    MissingDay(
                        date: day.date, timeZone: timeZone, now: now, palette: palette, scale: scale,
                        isStacked: isStacked)
                }
            }
        }
    }

    private func toggle(_ date: Date) {
        withAnimation(reduceMotion ? nil : .dayOpens) {
            opened = opened == date ? nil : date
        }
        remember?(opened)
    }
}

extension Animation {
    /// While a day opens or closes.
    static let dayOpens = Animation.timingCurve(0.22, 0.61, 0.36, 1, duration: 0.34)
}

/// Where a day stands on the page, and how far the page was scrolled then.
struct DayStand: Sendable, Equatable {
    let frame: CGRect
    let scrolled: CGFloat
}

/// One day: its row, what it tells once it is open, and its piece of the river behind both.
private struct RiverDay: View {
    let date: Date
    let day: DayForecast
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let palette: Palette
    let format: WeatherFormat
    let stretch: RiverStretch
    let isStacked: Bool
    let isOpen: Bool
    let toggle: () -> Void
    let showHours: ((Date) -> Void)?
    let reveal: ((DayStand) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) {
                Group {
                    if isStacked {
                        StackedDayRow(name: name, day: day, stretch: stretch, palette: palette, format: format)
                    } else {
                        RiverDayRow(name: name, day: day, stretch: stretch, palette: palette, format: format)
                    }
                }
                .contentShape(.rect)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen
                ? Text("Expanded", comment: "Spoken state of a day whose details are shown below it.")
                : Text("Collapsed", comment: "Spoken state of a day whose details are hidden."))
            if isOpen {
                OpenDay(
                    date: date, day: day, forecast: forecast, timeZone: timeZone, now: now, palette: palette,
                    format: format, stretch: stretch, isStacked: isStacked, showHours: showHours)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // While a day opens or closes its words must not lie over the next row. The river may, by a hair.
        .clipped()
        .background {
            if !isStacked {
                RiverView(stretch: stretch, now: isToday ? forecast.headline(at: now)?.temperature : nil)
            }
        }
        .onGeometryChange(for: DayStand?.self) { [isOpen] row in
            isOpen ? DayStand(frame: row.frame(in: .named(TodaySpace())), scrolled: row.scrolledToday) : nil
        } action: { old, new in
            if old == nil, let new { reveal?(new) }
        }
    }

    private var isToday: Bool { DayName.isToday(date, now: now, timeZone: timeZone) }

    private var name: Text { DayName.short(date, now: now, timeZone: timeZone) }

    private var spoken: Text { day.spoken(on: date, timeZone: timeZone, format: format) }
}

extension DayForecast {
    /// The whole day in one sentence.
    func spoken(on date: Date, timeZone: TimeZone, format: WeatherFormat) -> Text {
        let weekday = date.formatted(.inZone(timeZone).weekday(.wide).day())
        return Text(
            "\(weekday), \(Text(condition.name)), low \(format.spokenTemperature(low)), high \(format.spokenTemperature(high)), chance of precipitation \(format.percent(precipitationChance)), amount \(format.spokenRainAmount(precipitationAmount))",
            comment: "Spoken for one day. In order: weekday, condition, low, high, chance of rain or snow, its amount.")
    }
}

/// A day the forecast leaves out. The river stops before it and begins again after it.
private struct MissingDay: View {
    let date: Date
    let timeZone: TimeZone
    let now: Date
    let palette: Palette
    let scale: RiverScale
    let isStacked: Bool

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 0))
        layout {
            DayName.short(date, now: now, timeZone: timeZone)
                .font(.body.weight(.semibold))
                .frame(width: isStacked ? nil : 66 * scale.text, alignment: .leading)
            Text("No forecast for this day")
                .font(.subheadline)
                .foregroundStyle(Color(palette.ink2))
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, minHeight: scale.row, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Rows

/// The words left and right of the river.
private struct RiverDayRow: View {
    let name: Text
    let day: DayForecast
    let stretch: RiverStretch
    let palette: Palette
    let format: WeatherFormat

    @ScaledMetric(relativeTo: .body) private var symbolSize = 17

    var body: some View {
        RiverRowLayout(stretch: stretch) {
            name
                .fontWeight(.semibold)
                .riverColumn(.start(20))
            WeatherSymbol(name: day.symbolName, palette: palette)
                .sized(symbolSize)
                .riverColumn(.middle(99))
            if format.showsRain(day.precipitationAmount) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(format.rainAmount(day.precipitationAmount))
                        .fontWeight(.semibold)
                        .foregroundStyle(Color(palette.blue))
                    Text(format.percent(day.precipitationChance))
                        .fontWeight(.medium)
                        .foregroundStyle(Color(palette.ink2))
                }
                .font(.footnote)
                .tracking(-0.13)
                .riverColumn(.start(122))
            }
            Text(format.temperature(day.low))
                .fontWeight(.medium)
                .foregroundStyle(Color(palette.ink2))
                .riverColumn(.low)
            Text(format.temperature(day.high))
                .fontWeight(.semibold)
                .riverColumn(.high)
        }
        .font(.body)
        .tracking(-0.25)
        .monospacedDigit()
        .lineLimit(1)
    }
}

/// Where a piece of a row stands, in points at the usual text size.
private enum RiverColumn: LayoutValueKey {
    case start(CGFloat), middle(CGFloat), low, high

    static let defaultValue = RiverColumn.start(0)
}

extension View {
    fileprivate func riverColumn(_ column: RiverColumn) -> some View {
        layoutValue(key: RiverColumn.self, value: column)
    }
}

private struct RiverRowLayout: Layout {
    let stretch: RiverStretch

    /// Does not grow with the text.
    private static let margin: CGFloat = 20

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? stretch.scale.leastPageWidth, height: stretch.scale.row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let banks = stretch.scale.banks(stretch.day, width: bounds.width)
        let text = stretch.scale.text
        for subview in subviews {
            let (x, anchor): (CGFloat, UnitPoint) = switch subview[RiverColumn.self] {
            case .start(let x): (Self.margin + (x - Self.margin) * text, .leading)
            case .middle(let x): (Self.margin + (x - Self.margin) * text, .center)
            case .low: (banks.lowerBound - 7 * text, .trailing)
            case .high: (banks.upperBound + 8 * text, .leading)
            }
            subview.place(at: CGPoint(x: bounds.minX + x, y: bounds.midY), anchor: anchor, proposal: .unspecified)
        }
    }
}

/// A day for the largest text: the name and the sky, then the temperatures with their own short bar.
private struct StackedDayRow: View {
    let name: Text
    let day: DayForecast
    let stretch: RiverStretch
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                name
                Spacer()
                WeatherSymbol(name: day.symbolName, palette: palette)
            }
            HStack(spacing: 12) {
                Text(format.temperature(day.low))
                    .fontWeight(.medium)
                    .foregroundStyle(Color(palette.ink2))
                    .fixedSize()
                ReachBar(stretch: stretch)
                Text(format.temperature(day.high))
                    .fixedSize()
            }
            .monospacedDigit()
            if format.showsRain(day.precipitationAmount) {
                HStack(spacing: 14) {
                    Text(format.rainAmount(day.precipitationAmount))
                        .foregroundStyle(Color(palette.blue))
                    Text(format.percent(day.precipitationChance))
                        .fontWeight(.medium)
                        .foregroundStyle(Color(palette.ink2))
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .font(.body.weight(.semibold))
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

// MARK: - The river

private struct RiverView: View {
    let stretch: RiverStretch
    /// The present temperature, in the row of today.
    let now: Double?

    var body: some View {
        GeometryReader { space in
            let width = space.size.width
            let scale = stretch.scale
            RiverShape(stretch: stretch)
                .fill(LinearGradient(
                    colors: scale.colors,
                    startPoint: UnitPoint(x: scale.leading / width, y: 0),
                    endPoint: UnitPoint(x: (width - scale.trailing) / width, y: 0)))
            if let now {
                NowDot()
                    .position(x: dot(now, width: width), y: scale.row / 2)
            }
        }
        .drawnFromLeft()
        .accessibilityHidden(true)
    }

    private func dot(_ celsius: Double, width: CGFloat) -> CGFloat {
        let banks = stretch.scale.banks(stretch.day, width: width)
        let air = min(9, (banks.upperBound - banks.lowerBound) / 2)
        let room = max(0, width - stretch.scale.leading - stretch.scale.trailing)
        let x = stretch.scale.leading + room * stretch.scale.share(celsius)
        return min(max(x, banks.lowerBound + air), banks.upperBound - air)
    }
}

struct NowDot: View {
    var body: some View {
        Circle()
            .fill(.white)
            .stroke(.black.opacity(0.12), lineWidth: 1)
            .frame(width: 10, height: 10)
    }
}

private struct RiverShape: Shape {
    let stretch: RiverStretch

    func path(in rect: CGRect) -> Path {
        // A little into the next row, or a hairline of paper shows between two rows.
        let isLast = stretch.below == nil
        return stretch.path(in: CGSize(width: rect.width, height: rect.height + (isLast ? 0 : 0.5)))
    }
}

private struct ReachBar: View {
    let stretch: RiverStretch

    var body: some View {
        LinearGradient(colors: stretch.scale.colors, startPoint: .leading, endPoint: .trailing)
            .mask { ReachShape(low: stretch.scale.share(stretch.day.low), high: stretch.scale.share(stretch.day.high)) }
            .frame(height: 16)
            .drawnFromLeft()
    }
}

private struct ReachShape: Shape {
    let low: CGFloat
    let high: CGFloat

    func path(in rect: CGRect) -> Path {
        let width = max(rect.height, (high - low) * rect.width)
        let x = min(low * rect.width, rect.width - width)
        return Capsule().path(in: CGRect(x: x, y: 0, width: width, height: rect.height))
    }
}
