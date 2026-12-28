import SwiftUI
import WeatherFrogKit

/// The inside of the sheet in a wide window, from the warnings to the values, as high as it needs. The page around it
/// scrolls it, and draws the row with the mark of the service and the note on warnings under it.
struct WideSheet: View {
    let moment: Moment
    let stage: WideStage
    let palette: Palette
    let format: WeatherFormat
    @Binding var openDay: Date?
    /// The list is pushed in or somebody types, so wind and values step back.
    let isQuiet: Bool
    /// From the left to the right hand of the frog on the page. The words of a warning keep clear of them.
    var hands: ClosedRange<CGFloat>?

    /// Text size over the usual one, in hundredths, because a scaled 1 would be rounded.
    @ScaledMetric(relativeTo: .body) private var hundredth = 100
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var store = SheetStore()

    var body: some View {
        let type = WideType(scale: typeSize.isAccessibilitySize ? 1 : max(0.8, hundredth / 100))
        let warnings = (moment.forecast.warnings?.value.warnings ?? []).bySeverity
        VStack(alignment: .leading, spacing: moment.hasWarnings ? -Stage.corner : 0) {
            if moment.hasWarnings { block(warnings, type) }
            Group {
                if typeSize.isAccessibilitySize {
                    SheetList(moment: moment, palette: palette, format: format, isQuiet: isQuiet)
                } else {
                    SheetRest(
                        content: store.content(moment, stage: stage, type: type, format: format), palette: palette,
                        format: format, openDay: $openDay, isQuiet: isQuiet)
                }
            }
            .frame(width: stage.page, alignment: .topLeading)
            .frame(width: stage.sheetWidth, alignment: .topLeading)
            .background { if moment.hasWarnings { Paper(palette: palette) } }
        }
        .frame(width: stage.sheetWidth, alignment: .topLeading)
    }

    @ViewBuilder private func block(_ warnings: [OfficialWarning], _ type: WideType) -> some View {
        // The largest texts have the page to themselves, so the words of a warning grow with them there.
        let own = WideType(scale: hundredth / 100)
        let columns = store.columns(clearOf: hands, areKept: moment.isRenewingWarnings) { hands in
            WarningColumns(warnings, stage: stage, hands: hands, hasLabel: moment.isSample, type: own)
        }
        WideWarnings(warnings: warnings, columns: columns, width: stage.sheetWidth, type: own, palette: palette)
            .wideWarningsHeight(columns.visible)
    }
}

extension Moment {
    /// Made-up weather, which has a label on the edge of the sheet.
    fileprivate var isSample: Bool {
        #if SAMPLE_WEATHER
        credit == .sample
        #else
        false
        #endif
    }
}

/// The paper of the forecast over the foot of the warnings. It goes on under the row with the mark.
private struct Paper: View {
    let palette: Palette

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular)
        shape
            .fill(Color(palette.paper))
            .stroke(Color(palette.outline ?? palette.paper), lineWidth: palette.outline == nil ? 0 : 1.5)
            .padding(.bottom, -Stage.corner)
    }
}

/// Keeps what was worked out for as long as weather and room stay the same. Every opened day comes through here, and
/// measuring all words again would cost its first frames.
@MainActor private final class SheetStore {
    private struct Key: Equatable {
        let forecast: Forecast
        let timeZone: TimeZone
        let now: Date
        let warningsCheckedAt: Date?
        let hasWarnings: Bool
        let stage: WideStage
        let type: WideType
        let format: WeatherFormat
    }

    private var last: (key: Key, content: SheetContent)?
    private var columns: WarningColumns?

    /// Words that keep clear of the hands take the rim up, and the frog on it gets smaller. If the words came back up
    /// for that, both would go to and fro forever. So they only do when they are well clear of him.
    ///
    /// They are kept while the warnings are asked for anew, or the page would jump up and down again.
    func columns(
        clearOf hands: ClosedRange<CGFloat>?, areKept: Bool, _ make: (ClosedRange<CGFloat>?) -> WarningColumns
    ) -> WarningColumns {
        if areKept, let columns { return columns }
        let near = hands.map { ($0.lowerBound - 24)...($0.upperBound + 24) }
        let new = make(columns?.isUnderHands == true ? near : hands)
        columns = new
        return new
    }

    func content(_ moment: Moment, stage: WideStage, type: WideType, format: WeatherFormat) -> SheetContent {
        let key = Key(
            forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
            warningsCheckedAt: moment.warningsCheckedAt, hasWarnings: moment.hasWarnings, stage: stage,
            type: type, format: format)
        if let last, last.key == key { return last.content }
        let content = SheetContent(moment, stage: stage, type: type, format: format)
        last = (key, content)
        return content
    }
}

/// All that is worked out from the weather and the room.
struct SheetContent {
    let moment: Moment
    let type: WideType
    let plan: SheetPlan
    let days: [ForecastDay]
    let tales: [DayWords?]
    let hours: WideHours
    let river: LyingRiver?

    @MainActor init(_ moment: Moment, stage: WideStage, type: WideType, format: WeatherFormat) {
        self.moment = moment
        self.type = type
        let (forecast, timeZone, now) = (moment.forecast, moment.timeZone, moment.now)
        let known = forecast.signedDays(at: now, timeZone: timeZone, format: format)
        days = Array(ForecastDay.unbroken(known, timeZone: timeZone, now: now).prefix(10))
        tales = days.map { day in
            guard let own = day.forecast, day.reach != nil else { return nil }
            return DayWords(date: day.date, day: own, forecast: forecast, timeZone: timeZone, now: now, format: format)
        }
        river = LyingRiver(days.map(\.reach))

        let note = NoWarningWords(
            report: forecast.warnings?.value, checkedAt: moment.warningsCheckedAt, timeZone: timeZone)
        plan = SheetPlan(
            stage: stage, text: type.scale,
            contents: SheetPlan.Contents(
                now: moment.headline.map {
                    WindAndValues.height($0, stage: stage, type: type, format: format)
                } ?? 0,
                note: moment.hasWarnings || note.isEmpty ? nil : note.width(type), mark: 191 * type.scale),
            words: DayWidths(tales.compactMap(\.self), type: type))
        hours = WideHours(
            hours: moment.hours, measured: moment.signedHours(format), days: known, timeZone: timeZone, now: now,
            page: stage.page, margin: stage.margin, line: plan.hoursLine, type: type, format: format)
    }
}

extension NoWarningWords {
    /// In one line, as it stands in the row with the mark.
    func width(_ type: WideType) -> CGFloat {
        let first = none.map { type.strong.width($0) + 8 * type.scale } ?? 0
        return first + (rest.map { type.body.width($0) } ?? 0)
    }
}

/// Hours, ten days, wind and values.
private struct SheetRest: View {
    let content: SheetContent
    let palette: Palette
    let format: WeatherFormat
    @Binding var openDay: Date?
    let isQuiet: Bool

    @State private var jump: DayJump?
    @State private var aim: SheetAim?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let (plan, moment) = (content.plan, content.moment)
        let open = content.tales.firstIndex { $0 != nil && $0?.date == openDay }
        ZStack(alignment: .topLeading) {
            // The room for an open day is there at once, or the page could not be scrolled to its foot meanwhile.
            Color.clear
                .frame(height: height(open))
                .transaction { if open != nil { $0.animation = nil } }
                .accessibilityHidden(true)
            WideHoursStrip(
                hours: content.hours, palette: palette, format: format, timeZone: moment.timeZone, type: content.type,
                jump: jump)
                .equatable()
                .frame(width: plan.stage.page)
                .offset(y: plan.hoursTop)
            if let river = content.river {
                TenDays(
                    days: content.days, tales: content.tales, river: river, current: moment.headline?.temperature,
                    plan: plan, type: content.type, palette: palette, format: format, timeZone: moment.timeZone,
                    now: moment.now, openDay: openDay, toggle: toggle, showHours: showHours)
                    .offset(x: plan.stage.daysX, y: plan.daysTop)
            }
            if let headline = moment.headline {
                let isAway = isQuiet || open != nil
                WindAndValues(
                    headline: headline, plan: plan, type: content.type, palette: palette, format: format)
                    .offset(x: plan.stage.valuesX, y: plan.daysTop)
                    .opacity(isAway ? 0 : 1)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isAway)
                    .accessibilityHidden(isAway)
                    .allowsHitTesting(!isAway)
            }
        }
        .preference(key: SheetAim.Key.self, value: aim)
        .preference(key: WideSheetFits.self, value: plan.stage.isPushed ? nil : plan.height <= plan.stage.rest + 0.5)
        // However it was opened or closed.
        .onChange(of: openDay) { aim = SheetAim(isFoot: openDay != nil) }
        // A day that is over is not open any more, also when it was open before this sheet came.
        .onChange(of: open == nil, initial: true) { if open == nil, openDay != nil { openDay = nil } }
    }

    private func height(_ open: Int?) -> CGFloat {
        let plan = content.plan
        guard let open, let tale = content.tales[open] else { return plan.height }
        return plan.opened(river: plan.form.riverTop(tale), hasButton: tale.hasHours).height
    }

    private func toggle(_ date: Date) {
        withAnimation(reduceMotion ? nil : .dayOpens) { openDay = openDay == date ? nil : date }
    }

    private func showHours(_ date: Date) {
        jump = DayJump(day: date)
        withAnimation(reduceMotion ? nil : .smooth) { aim = SheetAim(isFoot: false) }
    }
}

/// With the largest texts everything stands under each other, as on the phone.
private struct SheetList: View {
    let moment: Moment
    let palette: Palette
    let format: WeatherFormat
    let isQuiet: Bool

    @State private var listed: Date?
    @State private var aim: SheetAim?

    var body: some View {
        let (forecast, timeZone, now) = (moment.forecast, moment.timeZone, moment.now)
        let run = HourRun(hours: moment.signedHours(format), timeZone: timeZone, now: now) {
            format.temperature($0.temperature)
        }
        VStack(alignment: .leading, spacing: 48) {
            VStack(spacing: 24) {
                HoursList(run: run, day: listed, palette: palette, format: format, timeZone: timeZone, note: nil) {
                    listed = nil
                }
                PartsRow(
                    hours: moment.hours, now: now, day: nil, palette: palette, format: format, timeZone: timeZone)
            }
            DaysRiver(
                forecast: forecast, timeZone: timeZone, now: now, palette: palette, format: format,
                showHours: { day in
                    listed = day
                    aim = SheetAim(isFoot: false)
                })
            VStack(alignment: .leading, spacing: 24) {
                WindSection(forecast: forecast, now: now, palette: palette, format: format)
                ValuesSection(forecast: forecast, now: now, palette: palette, format: format)
            }
            .opacity(isQuiet ? 0 : 1)
            .accessibilityHidden(isQuiet)
        }
        .padding(.top, 60)
        .padding(.bottom, 24)
        .preference(key: SheetAim.Key.self, value: aim)
    }
}
