import SwiftUI
import WeatherFrogKit

/// Everything on the sheet, in order.
struct TodayRows: View {
    let moment: Moment
    let stage: Stage
    let palette: Palette
    let format: WeatherFormat
    let jump: DayJump?
    @Binding var showsWarnings: Bool
    /// Asks for the hours of a day, which stand here on the page.
    let showHours: (Date, CGRect) -> Void
    let reveal: (DayStand) -> Void

    @State private var hoursFrame = CGRect.zero
    @ScaledMetric(relativeTo: .footnote) private var textScale = 1.0

    var body: some View {
        let hasWarnings = moment.forecast.warnings?.value.warnings.isEmpty == false
        VStack(spacing: 0) {
            if hasWarnings { warnings }
            VStack(spacing: 0) {
                if stage.hasLargeText, let range { rangeRow(range) }
                if !moment.hours.isEmpty {
                    hours(isUnderWarning: hasWarnings)
                } else if let note = moment.localTimeNote {
                    // Otherwise the hours say it.
                    Text(note)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color(palette.ink2))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Stage.margin)
                        .padding(.top, 40)
                }
                DaysRiver(
                    forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now, palette: palette,
                    format: format, showHours: { showHours($0, hoursFrame) }, reveal: reveal)
                    // Its title alone may come, the days follow.
                    .emerges(on: stage, showing: 34, over: 24)
                    .padding(.top, 56)
                SunSection(
                    forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now, palette: palette,
                    format: format)
                    .padding(.top, 56)
                WindSection(forecast: moment.forecast, now: moment.now, palette: palette, format: format)
                    .padding(.top, 22)
                ValuesSection(forecast: moment.forecast, now: moment.now, palette: palette, format: format)
                    .padding(.top, 24)
                if !hasWarnings { warnings.padding(.top, 36) }
                WeatherCreditView(credit: moment.credit, palette: palette)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Stage.margin)
                    .padding(.top, 22)
            }
            .frame(maxWidth: .infinity)
            .background {
                // On past the end of the page, where the page's own sheet would show again.
                if hasWarnings { LaidPaper(palette: palette).padding(.bottom, -stage.size.height) }
            }
            // The warning is longer than its words by as much.
            .padding(.top, hasWarnings ? -Stage.corner : 0)
        }
        .padding(.bottom, stage.size.height - stage.freeFoot)
    }

    private var warnings: some View {
        WarningsSection(
            forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now, palette: palette, format: format,
            checkedAt: moment.warningsCheckedAt, showsAll: $showsWarnings)
    }

    private func hours(isUnderWarning: Bool) -> some View {
        let next = UpcomingPart.next(hours: moment.hours, timeZone: moment.timeZone, now: moment.now)
        let run = HourRun(
            hours: moment.hours, timeZone: moment.timeZone, now: moment.now, textScale: textScale,
            isUnderWarning: isUnderWarning, hasDayLine: next.first?.day != next.last?.day
        ) { format.temperature($0.temperature) }
        return HoursSection(
            hours: moment.hours, now: moment.now, run: run, stage: stage, palette: palette, format: format,
            timeZone: moment.timeZone, note: moment.localTimeNote, jump: jump)
            .onGeometryChange(for: CGRect.self) {
                $0.frame(in: .named(TodaySpace()))
            } action: {
                hoursFrame = $0
            }
            .padding(.top, stage.hasLargeText ? 26 : 0)
    }

    private var range: DayRange? {
        moment.days.first.flatMap { moment.isToday($0) ? $0.forecast : nil }
            .map { DayRange(high: $0.high, low: $0.low) }
    }

    private func rangeRow(_ range: DayRange) -> some View {
        OneTextSize { DayRangeView(range: range, format: format, isStacked: false) }
            .foregroundStyle(Color(palette.ink))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Stage.margin)
            .padding(.top, 40)
    }
}

/// The paper over the foot of a warning, with the outline of the page's own sheet.
private struct LaidPaper: View {
    let palette: Palette

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        shape
            .fill(Color(palette.paper))
            .overlay {
                // Half of the line is cut off with the shape.
                if let outline = palette.outline { shape.stroke(Color(outline), lineWidth: 3) }
            }
            .clipShape(shape)
    }
}

/// Marks the scrolled content of the page.
struct TodaySpace: Hashable {}

extension GeometryProxy {
    /// Points Today is scrolled.
    nonisolated var scrolledToday: CGFloat {
        frame(in: .named(TodaySpace())).minY - frame(in: .scrollView(axis: .vertical)).minY
    }
}

extension View {
    /// What does not fit above the buttons while the page is at rest is not cut by them: it comes out of the
    /// paper as the sheet rises.
    /// - Parameters:
    ///   - height: how much of the view must fit, or `nil` for all of it.
    ///   - distance: the points in which it comes.
    func emerges(on stage: Stage, showing height: CGFloat? = nil, over distance: CGFloat) -> some View {
        visualEffect {
            [travel = stage.travel, foot = stage.freeFoot, isOff = stage.hasLargeText] row, proxy in
            let frame = proxy.frame(in: .scrollView(axis: .vertical))
            let scrolled = proxy.scrolledToday
            let covered = (height.map { frame.minY + $0 } ?? frame.maxY) - foot
            guard !isOff, scrolled < travel, covered > 0 else { return row.opacity(1) }
            // Even when little of it was covered at rest, it is gone there and comes over those few points.
            return row.opacity(1 - min(1, covered / max(1, min(distance, covered + max(0, scrolled)))))
        }
    }
}

/// While there is no weather: why, and what can be done.
struct NoWeatherRows: View {
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    let palette: Palette

    var body: some View {
        VStack(spacing: 16) {
            if let search {
                LocationPrompt(location: search)
                Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
            } else {
                switch weather.state {
                case .loading(isSlow: false):
                    Text("Loading the weather…")
                case .loading(isSlow: true):
                    Text("The weather service is not answering. Check your internet connection.")
                        .font(.title3)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Try again") { weather.tryAgain() }
                        .buttonStyle(.bordered)
                case .failed(let error):
                    AsleepView(error: error) { weather.tryAgain() }
                case .noPlace, .forecast:
                    EmptyView()
                }
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color(palette.ink))
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Stage.margin)
        // Clear of the frog's hands.
        .padding(.top, 62)
        .padding(.bottom, 126)
    }
}
