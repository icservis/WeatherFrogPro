import SwiftUI
import WeatherFrogKit

/// The page in a window as small as a phone, upright or on its side.
struct HourSide: View {
    let page: GraphPage
    let size: CGSize
    let safe: HourStage.Safe
    let isMirrored: Bool
    @Binding var walk: HourWalk

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // What has expired is never shown.
        let forecast = page.forecast.unexpired(at: page.now)
        let palette = Palette(
            page.backdrop(forecast), isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        Group {
            if size.width < 100 || size.height < 100 {
                // While a page comes up the system may first lay it out in no size at all.
                Color.clear
            } else if let forecast, let meteogram = page.meteogram(forecast) {
                let stage = HourStage(
                    window: size, safe: safe, typeSize: typeSize, last: GraphLayout.lastSlot(meteogram),
                    hasNote: page.localTimeNote != nil, isMirrored: isMirrored)
                let layout = page.layout(
                    meteogram, forecast, stage: stage.graph, isDark: colorScheme == .dark, isMirrored: isMirrored)
                let bar = HourBar(page: page, stage: stage, first: layout.hours.first?.text ?? "")
                let parts = GraphParts(
                    page: page, forecast: forecast, meteogram: meteogram, layout: layout, palette: palette)
                HourPage(
                    parts: parts,
                    sheet: HourSheet(
                        stage: stage, layout: layout,
                        names: HourNames(
                            layout: layout, stage: stage, meteogram: meteogram, days: forecast.days?.value ?? [],
                            place: bar.words, view: bar.days, format: page.format, timeZone: page.timeZone,
                            today: GraphPage.todayWord, enough: contrast == .increased ? 7 : HourNames.enough),
                        palette: palette),
                    bar: bar,
                    headline: stage.isStacked
                        ? GraphHeadline(
                            layout.spots.compactMap(parts.reading), width: size.width - 2 * stage.margin,
                            isLow: size.height < 480, type: stage.graph.type) : nil,
                    safeTop: safe.top, walk: $walk)
                    .onChange(of: meteogram.start, initial: true) { walk.begin(at: meteogram.start) }
            } else {
                GraphMissing(
                    page: page, palette: palette, size: size, margin: max(28, safe.side), top: safe.top,
                    bottom: safe.bottom)
                    .environment(\.layoutDirection, isMirrored ? .rightToLeft : .leftToRight)
                    .clockScheme(palette.isDark ? .dark : .light)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(palette.paper))
        .foregroundStyle(Color(palette.ink))
        .onAppear { if let pinned = page.pinned { walk.stand(at: pinned) } }
    }
}

/// The row of the buttons, with the place between them. It has to be measured, for the days share it on a phone on
/// its side.
struct HourBar: Hashable {
    let close, place, note, now: CGRect
    /// Everything that is written at the place's name.
    let words: CGRect
    /// Where the days can stand.
    let days: ClosedRange<CGFloat>

    static let nowIcon: CGFloat = 15
    static let nowPadding: (CGFloat, CGFloat) = (11, 16)
    static let nowSpace: CGFloat = 4
    /// A name longer than its room gets smaller before it is cut off.
    static let leastScale: CGFloat = 17 / 22

    @MainActor init(page: GraphPage, stage: HourStage, first: String) {
        let type = stage.graph.type
        let (window, button) = (stage.window, HourStage.button)
        let nowWidth = Self.nowPadding.0 + Self.nowIcon + Self.nowSpace + Self.nowPadding.1
            + GraphFont(size: type.name, weight: .semibold, tracking: -0.015 * type.name).width(first)
        close = CGRect(x: stage.margin, y: stage.top, width: button, height: button)
        now = CGRect(
            x: window.width - stage.margin - nowWidth, y: stage.top, width: nowWidth, height: button)

        let left = page.hasClose ? close.maxX + 12 : stage.margin
        let isSide = stage.graph.kind == .side
        let room = isSide ? min(200 * type.title / 22, window.width * 0.4) : now.minX - 12 - left
        let font = GraphFont(size: type.title, weight: .semibold, tracking: -0.02 * type.title)
        place = CGRect(
            x: left, y: stage.top + (button - type.titleLine) / 2, width: min(font.width(page.placeName), room),
            height: type.titleLine)
        if !isSide, let text = page.localTimeNote {
            let width = GraphFont(size: type.body, weight: .regular).width(String(localized: text))
            note = CGRect(x: left, y: place.maxY, width: min(width, room), height: type.bodyLine)
        } else {
            note = .null
        }
        words = place.union(note)
        let end = isSide ? now.minX - 18 : window.width - stage.margin
        days = min(isSide ? place.maxX + 24 : stage.foot, end)...end
    }
}

struct HourPage: View {
    let parts: GraphParts
    let sheet: HourSheet
    let bar: HourBar
    /// Only for the largest texts, one arrangement for all hours.
    let headline: GraphHeadline?
    let safeTop: CGFloat
    @Binding var walk: HourWalk

    var body: some View {
        let hour = sheet.road.held(walk.hour)
        if let headline {
            HourStack(parts: parts, sheet: sheet, headline: headline, top: safeTop, hour: hour, walk: $walk)
                .clockScheme(sheet.palette.isDark ? .dark : .light)
        } else {
            HourFull(parts: parts, sheet: sheet, bar: bar, hour: hour, walk: $walk)
                .clockScheme(clock(hour))
        }
    }

    private func clock(_ hour: Int) -> ColorScheme {
        // On its side a phone shows no clock.
        guard sheet.stage.melt != nil else { return sheet.palette.isDark ? .dark : .light }
        return sheet.names.heads[hour].isClockWhite ? .dark : .light
    }
}

// MARK: The usual page

private struct HourFull: View {
    let parts: GraphParts
    let sheet: HourSheet
    let bar: HourBar
    let hour: Int
    @Binding var walk: HourWalk

    var body: some View {
        let (page, stage, palette) = (parts.page, sheet.stage, sheet.palette)
        ZStack(alignment: .topLeading) {
            HourEnds(sheet: sheet, isLate: 2 * hour > sheet.road.last)
            HourChart(parts: parts, sheet: sheet, hour: hour, walk: $walk)
                .accessibilitySortPriority(2)
            HourTitle(page: page, bar: bar, ink: sheet.names.place[hour], type: stage.graph.type)
                .modifier(InWindow(frame: bar.words, sheet: sheet))
                .accessibilitySortPriority(4)
            HourReadout(reading: parts.reading(at: hour), sheet: sheet)
                .allowsHitTesting(false)
                // The chart says it.
                .accessibilityHidden(true)
            HourFoot(page: page, sheet: sheet)
                .accessibilitySortPriority(0)
            NowButton(isShown: hour > 0, sheet: sheet) { walk.goToNow() }
                .modifier(InWindow(frame: bar.now, sheet: sheet))
            if page.hasClose {
                CloseButton(palette: palette, action: page.close)
                    .modifier(InWindow(frame: bar.close, sheet: sheet))
                    .accessibilitySortPriority(5)
            }
        }
        .frame(width: stage.window.width, height: stage.window.height, alignment: .topLeading)
        .clipped()
        .accessibilityElement(children: .contain)
    }
}

/// Puts something at its place in the window, in the direction of the language.
private struct InWindow: ViewModifier {
    let frame: CGRect
    let sheet: HourSheet

    func body(content: Content) -> some View {
        let isMirrored = sheet.layout.isMirrored
        let place = sheet.inWindow(frame)
        content
            .environment(\.layoutDirection, isMirrored ? .rightToLeft : .leftToRight)
            .frame(width: place.width, height: place.height, alignment: isMirrored ? .trailing : .leading)
            .offset(x: place.minX, y: place.minY)
    }
}

/// The hours as VoiceOver and the keyboard know them.
private struct HourChart: View {
    let parts: GraphParts
    let sheet: HourSheet
    let hour: Int
    @Binding var walk: HourWalk

    @FocusState private var isFocused: Bool
    private static let keys: Set<KeyEquivalent> = [
        .leftArrow, .rightArrow, .upArrow, .downArrow, .pageUp, .pageDown, .home, .end,
    ]

    var body: some View {
        let page = parts.page
        HourScroller(road: sheet.road, walk: $walk) { HourStrip(sheet: sheet, hour: hour) }
            .accessibilityChartDescriptor(MeteogramAudioGraph(
                meteogram: parts.meteogram, timeZone: page.timeZone, format: page.format))
            .accessibilityLabel(Text(MeteogramSummary.text(
                parts.meteogram, timeZone: page.timeZone, format: page.format)))
            .accessibilityValue(Text(verbatim: parts.spoken(at: hour)))
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onKeyPress(keys: Self.keys, phases: [.down, .repeat]) { press in
                walk(press.key, isLong: press.modifiers.contains(.shift))
                return .handled
            }
            .onAppear { isFocused = true }
    }

    private func walk(_ key: KeyEquivalent, isLong: Bool) {
        let step = isLong ? 6 : 1
        let way = sheet.road.isMirrored ? -step : step
        switch key {
        case .rightArrow: walk.go(by: way)
        case .leftArrow: walk.go(by: -way)
        case .upArrow: walk.go(by: step)
        case .downArrow: walk.go(by: -step)
        case .pageUp: walk.go(by: 24)
        case .pageDown: walk.go(by: -24)
        case .home: walk.go(to: 0)
        default: walk.go(to: sheet.road.last)
        }
    }
}

private struct HourTitle: View {
    let page: GraphPage
    let bar: HourBar
    let ink: HourNames.Ink
    let type: GraphType

    var body: some View {
        InkedWord(ink: ink) {
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: page.placeName)
                    .font(.system(size: type.title, weight: .semibold))
                    .tracking(-0.02 * type.title)
                    .minimumScaleFactor(HourBar.leastScale)
                    .frame(width: bar.place.width, height: bar.place.height, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                if !bar.note.isNull, let note = page.localTimeNote {
                    Text(note)
                        .font(.system(size: type.body))
                        .minimumScaleFactor(0.7)
                        .frame(width: bar.note.width, height: bar.note.height, alignment: .leading)
                }
            }
            .lineLimit(1)
        }
        .allowsHitTesting(false)
    }
}

/// Rolls back to the first hour. Its room is always kept.
private struct NowButton: View {
    let isShown: Bool
    let sheet: HourSheet
    let action: () -> Void

    var body: some View {
        let size = sheet.stage.graph.type.name
        ZStack {
            if isShown {
                Button(action: action) {
                    HStack(spacing: HourBar.nowSpace) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 12.5, weight: .semibold))
                            .frame(width: HourBar.nowIcon)
                        Text(verbatim: sheet.layout.hours.first?.text ?? "")
                            .font(.system(size: size, weight: .semibold))
                            .tracking(-0.015 * size)
                    }
                    .fixedSize()
                    .padding(.leading, HourBar.nowPadding.0)
                    .padding(.trailing, HourBar.nowPadding.1)
                    .frame(height: max(HourStage.button, sheet.stage.graph.type.nameLine + 16))
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color(sheet.palette.ink))
                .modifier(SkyGlass(palette: sheet.palette, shape: .capsule))
                .accessibilityLabel(sheet.layout.startsNow
                    ? Text(
                        "Back to now",
                        comment: "Spoken for the button that moves the chart back to the running hour.")
                    : Text(verbatim: sheet.layout.hours.first?.text ?? ""))
                .accessibilitySortPriority(1)
                .transition(.opacity)
            }
        }
        .animation(.linear(duration: 0.2), value: isShown)
    }
}

/// The hour that is read. Nothing in it moves while the hours run.
private struct HourReadout: View {
    let reading: GraphReading
    let sheet: HourSheet

    var body: some View {
        let (stage, palette) = (sheet.stage, sheet.palette)
        let (place, type) = (stage.readout, stage.graph.type)
        let (left, right) = (place.words, place.end)
        ZStack(alignment: .topLeading) {
            if stage.isUpright {
                HourNumber(text: reading.temperature, sheet: sheet)
                row(left, right, y: 0, height: place.condition) {
                    Text(verbatim: reading.time)
                        .font(.system(size: place.hourSize, weight: .semibold))
                        .tracking(-0.02 * place.hourSize)
                }
            } else {
                row(left, right, y: 0, height: type.titleLine) {
                    GraphHourLine(reading: reading, size: place.hourSize)
                }
            }
            row(left, right, y: place.condition, height: (place.conditionSize * 1.3).rounded(.up)) {
                Text(verbatim: reading.condition)
                    .font(.system(size: place.conditionSize))
                    .tracking(-0.012 * place.conditionSize)
                    .foregroundStyle(Color(palette.ink2))
            }
            row(place.rows, place.rainEnd, y: place.rain, height: type.bodyLine) {
                HStack(spacing: 0) {
                    text(reading.rain, reading.isWet ? palette.blue : palette.ink)
                    if place.isWindBeside, let wind = reading.wind {
                        Spacer(minLength: 12)
                        text(wind, palette.ink)
                    }
                }
            }
            if !place.isWindBeside, let wind = reading.wind {
                row(place.rows, right, y: place.wind, height: type.bodyLine) {
                    text(wind, palette.ink)
                }
            }
        }
        .font(.system(size: type.body))
        .tracking(-0.01 * type.body)
    }

    /// The name and the value of a row in one text, so that both get smaller where the room is short.
    private func text(_ row: GraphReading.Row, _ color: LinearColor) -> Text {
        let size = sheet.stage.graph.type.body
        guard !row.name.isEmpty else {
            return Text(verbatim: row.value).foregroundStyle(Color(sheet.palette.ink2))
        }
        var name = AttributedString(row.name + "\u{2002}")
        name.foregroundColor = Color(sheet.palette.ink2)
        var value = AttributedString(row.value)
        value.foregroundColor = Color(color)
        value.font = .system(size: size, weight: .semibold).monospacedDigit()
        return Text(name + value)
    }

    private func row(
        _ left: CGFloat, _ right: CGFloat, y: CGFloat, height: CGFloat,
        @ViewBuilder _ content: () -> some View
    ) -> some View {
        content()
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .modifier(InWindow(
                frame: CGRect(x: left, y: sheet.stage.readout.y + y, width: right - left, height: height),
                sheet: sheet))
    }
}

/// The first thing one sees after the frog.
private struct HourNumber: View {
    let text: String
    let sheet: HourSheet

    @State private var figures = HourFigures()

    var body: some View {
        let place = sheet.stage.readout
        let figure = figures.figure(text, height: place.number, room: place.numberRoom)
        FigurePaint(
            path: figure.whole, scale: figure.height / Stage.figureHeight, palette: colors)
            .frame(width: figure.width, height: figure.height)
            // Digits run from left to right in every language.
            .environment(\.layoutDirection, .leftToRight)
            .modifier(InWindow(
                frame: CGRect(
                    x: sheet.stage.foot, y: place.y + place.numberTop + (place.number - figure.height) / 2,
                    width: figure.width, height: figure.height),
                sheet: sheet))
    }

    /// The number of Today is written on the sky, this one on paper.
    private var colors: Palette {
        var palette = sheet.palette
        palette.figure = (palette.isDark ? [0xffffff, 0xf3f6f8, 0xd5dee6] : [0x0d1a26, 0x0d1a26, 0x1b2c3b])
            .map(LinearColor.init(hex:))
        palette.shade = LinearColor(hex: palette.isDark ? 0x000000 : 0x0d1a26)
        return palette
    }
}

/// Keeps the numbers that were drawn: a quick flick reads 24 of them in a second. Nothing observes it.
@MainActor
private final class HourFigures {
    private struct Request: Hashable {
        let text: String
        let height, room: CGFloat
    }

    private var drawn: [Request: TemperatureFigure] = [:]

    func figure(_ text: String, height: CGFloat, room: CGFloat) -> TemperatureFigure {
        let request = Request(text: text, height: height, room: room)
        if let figure = drawn[request] { return figure }
        var figure = TemperatureFigure(text, height: height)
        // One wider than its room gets smaller as a whole.
        if figure.width > room { figure = figure.scaled(room / figure.width) }
        drawn[request] = figure
        return figure
    }
}

extension TemperatureFigure {
    fileprivate var whole: Path {
        var path = outline
        path.addPath(ring)
        return path
    }
}

/// Apple's mark and the link, and the label of a sample build: over them on a phone held upright, between them on
/// its side.
private struct HourFoot: View {
    let page: GraphPage
    let sheet: HourSheet

    var body: some View {
        let stage = sheet.stage
        let width = stage.window.width - 2 * stage.foot
        let credit = CGRect(x: stage.foot, y: stage.graph.credit, width: width, height: 44)
        if stage.isUpright {
            #if SAMPLE_WEATHER
            SampleLabel()
                .frame(maxWidth: .infinity)
                .modifier(InWindow(
                    frame: CGRect(x: stage.foot, y: stage.label, width: width, height: 27), sheet: sheet))
            #endif
            let bottom = stage.window.height - stage.graph.credit
            WeatherCreditView(credit: page.credit, isCompact: true, palette: sheet.palette)
                .modifier(InWindow(
                    frame: CGRect(
                        x: credit.minX, y: credit.minY, width: width, height: min(bottom, stage.creditHeight)),
                    sheet: sheet))
        } else {
            GraphFoot(page: page, palette: sheet.palette)
                .modifier(InWindow(frame: credit, sheet: sheet))
        }
    }
}

// MARK: The largest texts

/// The hour that is read stands over the chart. The page scrolls down and the hours scroll sideways.
private struct HourStack: View {
    let parts: GraphParts
    let sheet: HourSheet
    let headline: GraphHeadline
    let top: CGFloat
    let hour: Int
    @Binding var walk: HourWalk

    var body: some View {
        let (stage, graph) = (sheet.stage, sheet.stage.graph)
        GraphStack(
            parts: parts, reading: parts.reading(at: hour), headline: headline, size: stage.window,
            margin: stage.margin, top: top, isReadingSpoken: false
        ) {
            HourChart(parts: parts, sheet: sheet, hour: hour, walk: $walk)
                .frame(width: stage.window.width, height: graph.size.height)
                .background { HourEnds(sheet: sheet, isLate: 2 * hour > sheet.road.last) }
                .clipped()
        } foot: {
            // Its room is always kept, or the page would jump.
            NowButton(isShown: hour > 0, sheet: sheet) { walk.goToNow() }
                .frame(height: max(HourStage.button, graph.type.nameLine + 16))
                .padding(.vertical, 12)
        }
    }
}

extension GraphParts {
    /// One hour as a whole sentence, with what is measured now for the running one.
    fileprivate func spoken(at hour: Int) -> String {
        guard let spot = layout.spots.first(where: { $0.slot == hour }) else {
            let reading = reading(at: hour)
            return "\(reading.time), \(reading.condition)"
        }
        let isNow = hour == 0 && layout.startsNow
        return HourSentence.text(
            isNow ? spot.hour.measured(forecast.current?.value) : spot.hour, isNow: isNow, isFirstOfDay: true,
            timeZone: page.timeZone, format: page.format)
    }
}

extension HourForecast {
    fileprivate func measured(_ current: CurrentWeather?) -> HourForecast {
        guard let current else { return self }
        return HourForecast(
            date: date, condition: current.condition, symbolName: current.symbolName, isDaylight: current.isDaylight,
            temperature: current.temperature, feelsLike: current.feelsLike, dewPoint: current.dewPoint,
            precipitation: precipitation, precipitationChance: precipitationChance,
            precipitationAmount: precipitationAmount, snowfall: snowfall, humidity: current.humidity,
            pressure: current.pressure, cloudCover: current.cloudCover, visibility: current.visibility,
            uvIndex: current.uvIndex, wind: current.wind)
    }
}
