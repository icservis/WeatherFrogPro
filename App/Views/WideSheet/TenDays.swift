import SwiftUI
import WeatherFrogKit

/// The coming days beside each other, with the river lying under them. A chosen day opens where it stands.
struct TenDays: View {
    let days: [ForecastDay]
    /// What each day tells, in the same order.
    let tales: [DayWords?]
    let river: LyingRiver
    /// The present temperature, a dot in today.
    let current: Double?
    let plan: SheetPlan
    let type: WideType
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    let now: Date
    let openDay: Date?
    let toggle: (Date) -> Void
    let showHours: (Date) -> Void

    /// The day the keys are at. Whoever taps or clicks does not see it.
    @State private var cursor: Int?
    @State private var isTapped = false
    @FocusState private var isFocused: Bool
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let open = tales.firstIndex { $0 != nil && $0?.date == openDay }
        let columns = plan.columns(tales, open: open)
        let columnType = plan.columnType(days.map { name($0.date) }, type: type)
        ZStack(alignment: .topLeading) {
            LyingRiverView(river: river, columns: columns)
            if let open, plan.form.kind == .place {
                RoundedRectangle(cornerRadius: 23)
                    .fill(palette.chosenDay)
                    .frame(width: columns.column - 2, height: columns.height + 18)
                    .offset(x: columns.lefts[open] + 1, y: -9)
            }
            if let current, let dot = river.now(current, in: columns), open != 0 || plan.form.kind == .place {
                NowDot()
                    .position(dot)
                    .accessibilityHidden(true)
            }
            ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                // What a day tells when it is open is read before the next day.
                ZStack(alignment: .topLeading) {
                    column(day, index, columns, type: columnType, isOpen: index == open)
                    if index == open, let tale = tales[index] {
                        OpenDayWords(
                            tale: tale, index: index, river: river, columns: columns, plan: plan, type: type,
                            palette: palette, showHours: showHours)
                            .id(tale.date)
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilitySortPriority(Double(-index))
            }
        }
        .frame(width: plan.stage.page - 2 * plan.stage.margin + 12, height: columns.height, alignment: .topLeading)
        .focusable(interactions: .edit)
        .focused($isFocused)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow]) { move($0.key.step(direction), from: open) }
        .onKeyPress(keys: [.return, .space]) { _ in
            guard let index = cursor ?? open, tales.indices.contains(index), let tale = tales[index]
            else { return .ignored }
            toggle(tale.date)
            return .handled
        }
        .onChange(of: isFocused) {
            cursor = isFocused && !isTapped ? open ?? tales.firstIndex { $0 != nil } : nil
            isTapped = false
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Ten days"))
    }

    private func column(
        _ day: ForecastDay, _ index: Int, _ columns: RiverColumns, type: WideType, isOpen: Bool
    ) -> some View {
        DayColumnButton(
            day: day, banks: river.days[index].map { river.banks($0, in: columns) }, isOpen: isOpen,
            isAtCursor: isFocused && cursor == index, isNarrow: plan.stage.isNarrow, type: type,
            palette: palette, format: format, timeZone: timeZone, name: name(day.date)
        ) {
            cursor = nil
            if !isFocused { (isTapped, isFocused) = (true, true) }
            toggle(day.date)
        }
        .frame(width: columns.column, height: columns.height)
        .offset(x: columns.lefts[index])
    }

    private func name(_ date: Date) -> String { DayName.shortText(date, now: now, timeZone: timeZone) }

    private func move(_ step: Int, from open: Int?) -> KeyPress.Result {
        var next = (cursor ?? open ?? (step > 0 ? -1 : days.count)) + step
        // A day without a forecast has nothing to open.
        while tales.indices.contains(next), tales[next] == nil { next += step }
        guard tales.indices.contains(next) else { return .handled }
        cursor = next
        // Once a day is open, the keys turn from one to the next.
        if open != nil, let tale = tales[next] { toggle(tale.date) }
        return .handled
    }
}

extension Palette {
    /// The light ground of the open day.
    var chosenDay: Color {
        isDark ? .white.opacity(0.09) : Color(red: 20 / 255, green: 40 / 255, blue: 60 / 255).opacity(0.075)
    }
}

extension SheetPlan {
    func columns(_ tales: [DayWords?], open: Int?) -> RiverColumns {
        let fold = stage.foldBand.map { ($0.lowerBound - stage.daysX)...($0.upperBound - stage.daysX) }
        guard let open, let tale = tales[open] else {
            return RiverColumns(
                count: tales.count, column: stage.dayWidth, top: DayForm.closedTop(text), height: daysHeight,
                text: text, fold: fold)
        }
        let top = form.riverTop(tale)
        return RiverColumns(
            count: tales.count, column: form.closed, open: (open, form.open), top: top,
            height: opened(river: top, hasButton: tale.hasHours).days, text: text, fold: fold)
    }

    /// With larger text the names of the days may be wider than a day. Then all words of the days get smaller
    /// together, but never smaller than usual.
    func columnType(_ names: [String], type: WideType) -> WideType {
        let widest = names.map { type.name.width($0) }.max() ?? 0
        let room = min(form.closed, stage.dayWidth) + 2
        return WideType(scale: max(1, min(type.scale, type.scale * room / max(widest, 1))))
    }
}

/// One day: a button as high as the river under it.
private struct DayColumnButton: View {
    let day: ForecastDay
    let banks: ClosedRange<CGFloat>?
    let isOpen: Bool
    let isAtCursor: Bool
    /// Names and rain are a little smaller where the days stand closer.
    let isNarrow: Bool
    let type: WideType
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    let name: String
    let action: () -> Void

    @State private var isUnderPointer = false

    var body: some View {
        if let forecast = day.forecast, let banks {
            Button(action: action) { words(forecast, banks) }
                .buttonStyle(.plain)
                // The container has the keys.
                .focusable(false)
                .onHover { isUnderPointer = $0 }
                .accessibilityLabel(forecast.spoken(on: day.date, timeZone: timeZone, format: format))
                .accessibilityValue(isOpen
                    ? Text("Expanded", comment: "Spoken state of a day whose details are shown below it.")
                    : Text("Collapsed", comment: "Spoken state of a day whose details are hidden."))
        } else {
            VStack(spacing: 2) {
                title
                Text(verbatim: "–").foregroundStyle(Color(palette.ink2))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(name), ") + Text("No forecast for this day"))
        }
    }

    private var title: some View {
        Text(verbatim: name)
            .font(isNarrow ? .system(size: 16 * type.scale, weight: .semibold) : type.name.font)
            .tracking(type.name.tracking)
            .foregroundStyle(Color(palette.ink))
            .fixedSize()
            .frame(height: type.name.line)
    }

    private func words(_ forecast: DayForecast, _ banks: ClosedRange<CGFloat>) -> some View {
        let scale = type.scale
        return ZStack(alignment: .top) {
            title
            WeatherSymbol(name: forecast.symbolName, palette: palette)
                .sized(17.2 * scale)
                .frame(height: 27 * scale)
                .offset(y: 24 * scale)
            if format.showsRain(forecast.precipitationAmount) {
                VStack(spacing: 0) {
                    RainAmount(
                        text: format.rainAmount(forecast.precipitationAmount),
                        scale: isNarrow ? scale * 12 / 13 : scale)
                        .foregroundStyle(Color(palette.blue))
                        .frame(height: type.small.line)
                    Text(verbatim: format.percent(forecast.precipitationChance))
                        .font(isNarrow ? .system(size: 12 * scale, weight: .medium) : type.small.font)
                        .foregroundStyle(Color(palette.ink2))
                        .frame(height: type.small.line)
                }
                .tracking((isNarrow ? -0.36 : -0.26) * scale)
                .fixedSize()
                .offset(y: 52 * scale)
            }
            Text(verbatim: format.temperature(forecast.high))
                .font(type.name.font)
                .foregroundStyle(Color(palette.ink))
                .fixedSize()
                .frame(height: type.name.line)
                .offset(y: banks.lowerBound - 3 - type.name.line)
            Text(verbatim: format.temperature(forecast.low))
                .font(.system(size: type.name.size, weight: .medium))
                .foregroundStyle(Color(palette.ink2))
                .fixedSize()
                .frame(height: type.name.line)
                .offset(y: banks.upperBound + 3)
        }
        .tracking(type.name.tracking)
        .monospacedDigit()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            RoundedRectangle(cornerRadius: 23)
                .fill(palette.chosenDay)
                .opacity((isUnderPointer || isAtCursor) && !isOpen ? 0.6 : 0)
                .padding(.horizontal, 1)
                .padding(.vertical, -9)
        }
        // As under the hours. A ring would cut through the words, which are as wide as the day.
        .overlay(alignment: .bottom) { FocusMark(isOn: isAtCursor, palette: palette, width: isNarrow ? 28 : 36) }
        .contentShape(.rect)
    }
}

private struct LyingRiverView: View {
    let river: LyingRiver
    let columns: RiverColumns

    var body: some View {
        LinearGradient(colors: river.colors, startPoint: .top, endPoint: .bottom)
            .frame(width: columns.width, height: max(1, columns.bottom - columns.top))
            .offset(y: columns.top)
            .frame(width: columns.width, height: columns.height, alignment: .topLeading)
            .mask(alignment: .topLeading) { LyingRiverShape(river: river, columns: columns) }
            .accessibilityHidden(true)
    }
}

private struct LyingRiverShape: Shape {
    let river: LyingRiver
    var columns: RiverColumns

    var animatableData: RiverColumns.Numbers {
        get { columns.animatableData }
        set { columns.animatableData = newValue }
    }

    func path(in rect: CGRect) -> Path { river.path(in: columns) }
}
