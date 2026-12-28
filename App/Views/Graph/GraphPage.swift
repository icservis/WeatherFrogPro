import SwiftUI
import WeatherFrogKit

/// The next 72 hours. The edge of the sheet is the temperature, and the sky above carries the weather.
///
/// It fills the window it is given. A window as small as a phone shows a part of the hours, which a finger moves,
/// see `HourPage`. A larger one shows them all.
struct GraphPage: View {
    let placeName: String
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let format: WeatherFormat
    let credit: CreditModel.Credit
    /// Says that the times are those of the place, when they differ from the device's.
    let localTimeNote: LocalizedStringResource?
    /// Reads this many hours after the first one from the start. For the gallery.
    let pinned: Int?
    /// Without it there is another way out, as turning the phone back.
    let hasClose: Bool
    /// The page of a wide window whose place this one takes. The window has decided then how it is arranged: beside
    /// open places the room alone would say something else.
    let wide: WideStage?
    /// How much of the page can be seen beside a list. The mark and the link stand in it.
    let sight: CGFloat?
    /// The room of a page that comes in from the edge of the screen. Asked for on its way the system answers with
    /// another safe area for every place, and all of it would be laid out anew while it moves.
    let room: Room?
    /// Where the page finds its hour again after it was gone for lack of weather.
    private let rest: HourRest?
    let close: () -> Void

    /// What the safe area leaves, and what it takes.
    struct Room {
        let size: CGSize
        let insets: EdgeInsets
    }

    /// Kept here, so that the hour stays when the phone is turned.
    @State private var walk: HourWalk
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    init(
        placeName: String, forecast: Forecast, timeZone: TimeZone, now: Date, format: WeatherFormat,
        credit: CreditModel.Credit, localTimeNote: LocalizedStringResource? = nil, pinned: Int? = nil,
        hasClose: Bool = true, wide: WideStage? = nil, sight: CGFloat? = nil, room: Room? = nil,
        rest: HourRest? = nil, close: @escaping () -> Void
    ) {
        self.placeName = placeName
        self.forecast = forecast
        self.timeZone = timeZone
        self.now = now
        self.format = format
        self.credit = credit
        self.localTimeNote = localTimeNote
        self.pinned = pinned
        self.hasClose = hasClose
        self.wide = wide
        self.sight = sight
        self.room = room
        self.rest = rest
        self.close = close
        _walk = State(initialValue: rest?.walk ?? HourWalk())
    }

    var body: some View {
        Group {
            if let wide {
                GraphSide(
                    page: subject(
                        size: CGSize(width: wide.sheetWidth, height: wide.height),
                        // A page that scrolls begins its name four points further down.
                        safe: HourStage.Safe(
                            top: wide.wordsTop - 4, bottom: wide.isMac ? 12 : 22,
                            sides: PageSides(leading: wide.margin, trailing: wide.margin))),
                    walk: $walk, close: close)
                    .equatable()
            } else if let room {
                filling(room, sides: PageSides(room.insets))
            } else {
                GeometryReader { space in
                    // Read here, inside, they are always from left to right.
                    let sides = PageSides(space.safeAreaInsets)
                    filling(
                        Room(size: space.size, insets: space.safeAreaInsets),
                        sides: direction == .rightToLeft ? sides.mirrored : sides)
                        .ignoresSafeArea()
                }
            }
        }
        .modifier(HourMemory(walk: $walk, rest: rest))
        .environment(\.weatherFormat, format)
        // Everything has its place already, turned round where that is needed.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Arranged by the room there is.
    /// - Parameter sides: the page is laid out from the left. In a language that begins at the right its beginning lies
    ///   there.
    private func filling(_ room: Room, sides: PageSides) -> some View {
        let insets = room.insets
        let size = CGSize(
            width: room.size.width + insets.leading + insets.trailing,
            height: room.size.height + insets.top + insets.bottom)
        let subject = subject(
            size: size, safe: HourStage.Safe(top: insets.top, bottom: insets.bottom, sides: sides))
        // A stack and not a group, out of which the way they follow each other would take the place of the way the page
        // comes and goes.
        return ZStack {
            switch PageLayout(
                width: room.size.width, height: size.height, hasLargeText: typeSize.isAccessibilitySize) {
            case .phone, .chart:
                HourSide(page: subject, walk: $walk, close: close).equatable()
                    // Another page, or the system moves each of its parts by itself while the phone turns: the sky
                    // away from the line, and the words over both.
                    .id(size.width > size.height)
                    .transition(.identity)
            case .column, .places:
                GraphSide(page: subject, walk: $walk, close: close).equatable()
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func subject(size: CGSize, safe: HourStage.Safe) -> GraphSubject {
        GraphSubject(
            placeName: placeName, forecast: forecast, timeZone: timeZone, now: now, format: format, credit: credit,
            localTimeNote: localTimeNote, pinned: pinned, hasClose: hasClose, wide: wide, sight: sight,
            size: size, safe: safe, typeSize: typeSize, isMirrored: direction == .rightToLeft,
            isDark: colorScheme == .dark,
            hasIncreasedContrast: contrast == .increased)
    }
}

/// Notes the hour that is read. Apart from the page, which would else be made anew with every hour.
private struct HourMemory: ViewModifier {
    @Binding var walk: HourWalk
    let rest: HourRest?

    func body(content: Content) -> some View {
        content.onChange(of: walk) { rest?.walk = walk }
    }
}

// MARK: What every arrangement shows

extension GraphSubject {
    /// The sky of the page the chart is opened from.
    var weather: SkyWeather? { forecast?.skyWeather(at: now, timeZone: timeZone, format: format) }
    var backdrop: Backdrop { weather?.backdrop ?? .cloud }

    var palette: Palette { Palette(backdrop, isDark: isDark, hasIncreasedContrast: hasIncreasedContrast) }

    func meteogram(_ forecast: Forecast) -> Meteogram? {
        Meteogram(
            hours: forecast.signedHours(at: now, format: format), days: forecast.days?.value ?? [], timeZone: timeZone,
            now: now)
    }

    func layout(
        _ meteogram: Meteogram, _ forecast: Forecast, stage: GraphStage, window: WindowSky? = nil
    ) -> GraphLayout {
        var layout = GraphLayout(
            meteogram: meteogram, place: forecast.place, days: forecast.days?.value ?? [],
            backdrop: backdrop, weather: weather, isDark: isDark, stage: stage, title: placeName,
            note: localTimeNote.map { String(localized: $0) }, window: window, format: format, timeZone: timeZone,
            now: now, words: GraphLayout.Words(now: Self.nowWord, today: Self.todayWord))
        layout.isMirrored = isMirrored
        return layout
    }

    static var nowWord: String {
        String(localized: "Now", comment: "In place of the time, under the running hour.")
    }

    static var todayWord: String { String(localized: "Today", comment: "Over the hours of the running day.") }
}

/// All of the hours at once.
private struct GraphSide: View, Equatable {
    let page: GraphSubject
    @Binding var walk: HourWalk
    let close: () -> Void

    /// Every way out of a page leads to the same place, so an older one is as good.
    nonisolated static func == (one: GraphSide, other: GraphSide) -> Bool { one.page == other.page }

    var body: some View {
        let (size, isMirrored, palette, stage) = (page.size, page.isMirrored, page.palette, self.stage)
        // Clear of the system's bar at the side of an iPhone Duo.
        let room = CGSize(width: size.width - (page.wide?.bar ?? 0), height: size.height)
        Group {
            if !stage.hasRoom {
                Color.clear
            } else if let forecast = page.forecast, let meteogram = page.meteogram(forecast) {
                let layout = page.layout(meteogram, forecast, stage: stage, window: sky(palette, stage))
                let parts = GraphParts(
                    page: page, forecast: forecast, meteogram: meteogram, layout: layout, palette: palette,
                    close: close)
                Group {
                    if stage.kind == .stacked {
                        HeldStack(
                            parts: parts, walk: $walk,
                            headline: GraphHeadline(
                                layout.spots.compactMap(parts.reading), width: room.width - 2 * stage.margin,
                                isLow: size.height < 480, type: stage.type),
                            size: room, margin: stage.margin, top: page.safe.top)
                    } else {
                        GraphFull(parts: parts, walk: $walk)
                    }
                }
                .onAppear { walk.arrive() }
                .onChange(of: meteogram.start, initial: true) { walk.begin(at: meteogram.start) }
            } else {
                GraphMissing(
                    page: page, palette: palette, size: room, margin: page.safe.sides.atLeast(28), top: page.safe.top,
                    bottom: page.safe.bottom, close: close)
                    .environment(\.layoutDirection, isMirrored ? .rightToLeft : .leftToRight)
            }
        }
        .frame(width: size.width, height: size.height, alignment: isMirrored ? .topTrailing : .topLeading)
        // The sky and the sheet fill the page. Where the sky fades, the window's own is behind it.
        .background(Color(palette.paper).opacity(stage.fade > 0 ? 0 : 1))
        .foregroundStyle(Color(palette.ink))
    }

    /// The window's sky, as `WideSky` paints it.
    private func sky(_ palette: Palette, _ stage: GraphStage) -> WindowSky? {
        guard let wide = page.wide, stage.fade > 0 else { return nil }
        let weather = page.weather
        return WindowSky(
            fields: weather.map { SkyTones($0, isDark: page.isDark).fields } ?? palette.sky,
            light: WideLight(wide, isMirrored: page.isMirrored), origin: wide.origin + wide.push,
            cover: weather.flatMap { WideColors.cover($0, isDark: page.isDark) })
    }

    private var stage: GraphStage {
        let (size, margin, typeSize) = (page.size, page.safe.side, page.typeSize)
        if let wide = page.wide { return GraphStage(wide, typeSize: typeSize) }
        let whole = GraphStage(size: size, margin: margin, typeSize: typeSize, bar: page.safe.top)
        guard whole.kind == .stacked else { return whole }
        // As high as it needs to be. The page scrolls.
        let height = max(GraphStage.stackedHeight(typeSize), min(size.height * 0.6, 420))
        return GraphStage(
            .stacked, size: CGSize(width: size.width, height: height), margin: margin, typeSize: typeSize)
    }
}

/// What every arrangement of the page needs.
struct GraphParts {
    let page: GraphSubject
    let forecast: Forecast
    let meteogram: Meteogram
    let layout: GraphLayout
    let palette: Palette
    let outlook: String?
    /// The chart in one sentence, for VoiceOver.
    let summary: String
    let close: () -> Void

    init(
        page: GraphSubject, forecast: Forecast, meteogram: Meteogram, layout: GraphLayout, palette: Palette,
        close: @escaping () -> Void
    ) {
        self.page = page
        self.forecast = forecast
        self.meteogram = meteogram
        self.layout = layout
        self.palette = palette
        self.close = close
        summary = MeteogramSummary.text(meteogram, timeZone: page.timeZone, format: page.format)
        let outlook = Outlook(
            hours: forecast.hours?.value ?? [], days: forecast.days?.value ?? [],
            headline: forecast.headline(at: page.now), now: page.now, timeZone: page.timeZone)
        // The first sentence is about rain, if there is one about it. It stands without its full stop.
        self.outlook = outlook?.precipitation == nil
            ? nil
            : outlook?.sentences(page.format).first.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }
    }

    /// The hour asked for, or else the first.
    func reading(_ spot: GraphLayout.Spot?) -> GraphReading? {
        (spot ?? layout.spots.first).map { spot in
            GraphReading(
                spot.hour, isFirst: spot.slot == 0, current: forecast.current?.value, layout: layout,
                outlook: outlook, timeZone: page.timeZone, format: page.format)
        }
    }

    /// Of an hour counted from the first one, which can be missing.
    func reading(at hour: Int) -> GraphReading {
        layout.spots.first { $0.slot == hour }.flatMap(reading)
            ?? GraphReading(
                missing: meteogram.start.addingTimeInterval(Double(hour) * 3600), timeZone: page.timeZone,
                format: page.format)
    }

    /// The hour asked for. The first one is what the page says anyway.
    func selected(_ walk: HourWalk) -> GraphLayout.Spot? {
        walk.hour == 0 ? nil : layout.spots.first { $0.slot == walk.hour }
    }

    var pinned: GraphLayout.Spot? {
        page.pinned.flatMap { slot in layout.spots.first { $0.slot == slot } }
    }
}

// MARK: The usual page

private struct GraphFull: View {
    let parts: GraphParts
    @Binding var walk: HourWalk

    var body: some View {
        let (layout, palette) = (parts.layout, parts.palette)
        let selected = parts.selected(walk)
        let stage = layout.stage
        ZStack(alignment: .topLeading) {
            GraphChart(layout: layout, palette: palette)
            GraphReader(parts: parts, isHeldFirst: false, walk: $walk)
            spoken(layout.title, parts.page.placeName)
                .accessibilityAddTraits(.isHeader)
                .accessibilitySortPriority(4)
            if let note = layout.note {
                spoken(note, note.label.text)
                    .accessibilitySortPriority(3.5)
            }
            if let reading = parts.reading(selected ?? parts.pinned) {
                GraphShelf(reading: reading, layout: layout, palette: palette)
                    // The chart says it.
                    .accessibilityHidden(true)
            }
            GraphFoot(page: parts.page, palette: palette, hasNote: layout.note == nil)
                .environment(\.layoutDirection, layout.isMirrored ? .rightToLeft : .leftToRight)
                .frame(width: stage.size.width - stage.bar - 2 * stage.margin, height: 44)
                .position(x: layout.x((stage.size.width - stage.bar) / 2), y: stage.credit + 22)
                .accessibilitySortPriority(0)
            if parts.page.hasClose {
                CloseButton(palette: palette, action: parts.close)
                    .position(layout.middle(CGRect(origin: stage.button, size: CGSize(width: 44, height: 44))))
                    .accessibilitySortPriority(5)
            }
        }
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }

    /// Words on the sky, which the chart draws, for VoiceOver.
    private func spoken(_ name: GraphLayout.Name, _ text: String) -> some View {
        Text(verbatim: text)
            .foregroundStyle(.clear)
            .frame(width: name.label.frame.width, height: name.label.frame.height)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: text))
            .position(parts.layout.middle(name.label.frame))
    }
}

extension GraphLayout {
    fileprivate func middle(_ frame: CGRect) -> CGPoint {
        let frame = self.frame(frame)
        return CGPoint(x: frame.midX, y: frame.midY)
    }
}

/// The hour that is read, under the frog, and its rain and wind on the lines of their rows.
private struct GraphShelf: View {
    let reading: GraphReading
    let layout: GraphLayout
    let palette: Palette

    var body: some View {
        let stage = layout.stage
        let edge = layout.spots.first?.point.y ?? stage.top
        let top = stage.reading(below: edge)
        let line = stage.type.bodyLine
        // Down from the middle of a small word to the middle of a larger one.
        let lift = (line - stage.type.smallLine) / 2
        ZStack(alignment: .topLeading) {
            row(top, stage.type.titleLine) { GraphHourLine(reading: reading, size: stage.type.title) }
            row(top + stage.type.titleLine, line) {
                Text(verbatim: reading.condition).foregroundStyle(Color(palette.ink2))
            }
            row(stage.rain - 1, line) {
                GraphRow(row: reading.rain, value: reading.isWet ? palette.blue : palette.ink, palette: palette)
            }
            if let wind = reading.wind {
                row(stage.wind - lift, line) { GraphRow(row: wind, value: palette.ink, palette: palette) }
            }
            if stage.kind == .wide, let gust = reading.gust {
                row(stage.wind - lift + line, line) { GraphGust(gust: gust, palette: palette) }
            }
        }
        .font(.system(size: stage.type.body))
        .tracking(-0.01 * stage.type.body)
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func row(_ y: CGFloat, _ height: CGFloat, @ViewBuilder _ content: () -> some View) -> some View {
        let stage = layout.stage
        // Up to the first word or column of the chart.
        let frame = layout.frame(
            CGRect(x: stage.margin, y: y, width: stage.first - stage.margin - 8, height: height))
        return content()
            .environment(\.layoutDirection, layout.isMirrored ? .rightToLeft : .leftToRight)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: frame.width, height: height, alignment: layout.isMirrored ? .trailing : .leading)
            .offset(x: frame.minX, y: y)
    }
}

struct GraphHourLine: View {
    let reading: GraphReading
    let size: CGFloat

    var body: some View {
        Text("\(Text(verbatim: reading.time).fontWeight(.semibold)) \(Text(verbatim: reading.temperature))",
            comment: "Chart readout: the time, then the temperature.")
            .font(.system(size: size))
            .tracking(-0.02 * size)
    }
}

struct GraphRow: View {
    let row: GraphReading.Row
    let value: LinearColor
    let palette: Palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if !row.name.isEmpty {
                Text(verbatim: row.name).foregroundStyle(Color(palette.ink2))
            }
            // A sentence is no value.
            Text(verbatim: row.value)
                .fontWeight(row.name.isEmpty ? .regular : .semibold)
                .foregroundStyle(Color(row.name.isEmpty ? palette.ink2 : value))
                .multilineTextAlignment(.leading)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct GraphGust: View {
    let gust: String
    let palette: Palette

    var body: some View {
        Text(
            "Gusts \(Text(verbatim: gust).fontWeight(.semibold).foregroundStyle(Color(palette.ink)))",
            comment: "Chart readout: speed of wind gusts.")
            .foregroundStyle(Color(palette.ink2))
    }
}

// MARK: The largest texts

/// The hour that is read stands over the chart, on paper. What does not fit is scrolled, but the readout stays,
/// so that whoever holds a finger on the chart sees what it reads.
struct GraphStack<Chart: View, Foot: View>: View {
    let parts: GraphParts
    let reading: GraphReading?
    let headline: GraphHeadline
    let size: CGSize
    let margin: PageSides
    let top: CGFloat
    /// The chart says the hour itself to VoiceOver.
    var isReadingSpoken = true
    @ViewBuilder let chart: Chart
    /// Between the chart and the credit.
    @ViewBuilder let foot: Foot

    var body: some View {
        let (layout, palette) = (parts.layout, parts.palette)
        let direction: LayoutDirection = layout.isMirrored ? .rightToLeft : .leftToRight
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                // In a wide window the name stands still, see `HeldStack`.
                if parts.page.wide == nil {
                    // A long name in large text goes below the button, or it would break within the word.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { heading }
                        VStack(alignment: .leading, spacing: 8) { heading }
                    }
                    .padding(margin.inward)
                    .padding(.top, max(14 - top, 4))
                    .frame(width: size.width, alignment: .leading)
                    .environment(\.layoutDirection, direction)
                }
                Section {
                    chart
                    VStack(alignment: .leading, spacing: 0) {
                        foot
                        GraphFoot(page: parts.page, palette: palette)
                    }
                    .padding(margin.inward)
                    .padding(.bottom, 24)
                    .frame(width: size.width, alignment: .leading)
                    .environment(\.layoutDirection, direction)
                } header: {
                    if let reading {
                        GraphHeadlines(reading: reading, headline: headline, palette: palette)
                            .accessibilityHidden(true, isEnabled: !isReadingSpoken)
                            .padding(margin.inward)
                            .padding(.top, 10)
                            .padding(.bottom, 14)
                            .frame(width: size.width, alignment: .leading)
                            .background {
                                // Only over the chart. Before that it would cut off the button's shadow.
                                Color(palette.paper).visualEffect { paper, space in
                                    paper.opacity(space.frame(in: .scrollView).minY < 1 ? 1 : 0)
                                }
                            }
                            .environment(\.layoutDirection, direction)
                    }
                }
            }
            .frame(width: size.width)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Nothing passes under the clock.
        .clipped()
        .padding(.top, top)
    }

    @ViewBuilder private var heading: some View {
        let title = parts.layout.stage.type.title
        if parts.page.hasClose { CloseButton(palette: parts.palette, action: parts.close) }
        Text(verbatim: parts.page.placeName)
            .font(.system(size: title, weight: .semibold))
            .tracking(-0.02 * title)
            // A line for every word at the most: one that is longer than the line gets smaller and does not break.
            .lineLimit(max(parts.page.placeName.split(separator: " ").count, 1))
            .minimumScaleFactor(0.5)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

/// All of the hours, read with a finger that rests.
private struct HeldStack: View {
    let parts: GraphParts
    @Binding var walk: HourWalk
    let headline: GraphHeadline
    let size: CGSize
    let margin: CGFloat
    let top: CGFloat

    var body: some View {
        let wide = parts.page.wide
        VStack(alignment: .leading, spacing: 0) {
            if let wide { name(wide) }
            GraphStack(
                parts: parts, reading: parts.reading(parts.selected(walk) ?? parts.pinned), headline: headline,
                size: size, margin: PageSides(leading: margin, trailing: margin), top: wide == nil ? top : 0,
                isReadingSpoken: false
            ) {
                ZStack(alignment: .topLeading) {
                    GraphChart(layout: parts.layout, palette: parts.palette)
                    GraphReader(parts: parts, isHeldFirst: true, walk: $walk)
                }
            } foot: {
            }
        }
    }

    /// As on the page whose place the chart takes, and beside the button that closes it. The rest scrolls below.
    private func name(_ wide: WideStage) -> some View {
        Text(verbatim: parts.page.placeName)
            .wideText(.title, weight: .semibold)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .padding(.leading, wide.margin)
            .padding(.trailing, wide.capsuleMargin + 44 + 14)
            .frame(width: size.width, alignment: .leading)
            .frame(minHeight: max(0, wide.capsuleTop + wide.capsuleHeight + 4 - wide.wordsTop), alignment: .top)
            .padding(.top, wide.wordsTop)
            .environment(\.layoutDirection, parts.layout.isMirrored ? .rightToLeft : .leftToRight)
    }
}

struct GraphHeadlines: View {
    let reading: GraphReading
    let headline: GraphHeadline
    let palette: Palette

    var body: some View {
        let rainHeight = CGFloat(headline.rainLines) * headline.bodyLine
        VStack(alignment: .leading, spacing: GraphHeadline.lineSpace) {
            if headline.isHourBeside {
                HStack(alignment: .firstTextBaseline, spacing: GraphHeadline.hourSpace) { hour; condition }
                    .frame(height: headline.titleLine)
            } else {
                hour.frame(height: headline.titleLine)
                condition.frame(height: headline.bodyLine)
            }
            if headline.areRowsBeside {
                HStack(alignment: .firstTextBaseline, spacing: GraphHeadline.rowSpace) {
                    rain.frame(width: headline.rainWidth, alignment: .leading)
                    wind
                }
                .frame(height: rainHeight)
            } else {
                rain.lineLimit(headline.rainLines).frame(height: rainHeight, alignment: .top)
                if headline.hasWind { wind.frame(height: headline.bodyLine) }
            }
        }
        .font(.system(size: headline.bodySize))
        .monospacedDigit()
        .lineLimit(1)
        // The widths are measured. This is only for a point that is missing.
        .minimumScaleFactor(0.8)
        .frame(height: headline.height, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    private var hour: some View { GraphHourLine(reading: reading, size: headline.titleSize) }

    private var condition: some View {
        Text(verbatim: reading.condition).foregroundStyle(Color(palette.ink2))
    }

    private var rain: some View {
        GraphRow(row: reading.rain, value: reading.isWet ? palette.blue : palette.ink, palette: palette)
    }

    @ViewBuilder private var wind: some View {
        if let wind = reading.wind { GraphRow(row: wind, value: palette.ink, palette: palette) }
    }
}

// MARK: Reading one hour

/// Finger, pointer, arrow keys and VoiceOver.
private struct GraphReader: View {
    let parts: GraphParts
    /// The page scrolls, so a finger has to rest before it reads.
    let isHeldFirst: Bool
    @Binding var walk: HourWalk

    @FocusState private var isFocused: Bool
    private var selected: GraphLayout.Spot? { parts.selected(walk) }

    var body: some View {
        let layout = parts.layout
        let stage = layout.stage
        GraphWords(layout: layout, palette: parts.palette, selected: selected ?? parts.pinned)
            .frame(width: stage.size.width, height: stage.size.height)
            .contentShape(.rect)
            .modifier(GraphTouch(isHeldFirst: isHeldFirst) { x in
                if x != nil { isFocused = true }
                read(x)
            })
            .onContinuousHover { phase in
                switch phase {
                case .active(let place): read(place.x)
                case .ended: read(nil)
                }
            }
            .focusable()
            .focusEffectDisabled()
            .focused($isFocused)
            .onKeyPress(keys: [.leftArrow, .rightArrow], phases: [.down, .repeat]) { press in
                let way = (press.key == .rightArrow ? 1 : -1) * (layout.isMirrored ? -1 : 1)
                walk(way * (press.modifiers.contains(.shift) ? 6 : 1))
                return .handled
            }
            .onAppear { isFocused = true }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: parts.summary))
            .accessibilityValue(Text(verbatim: spoken))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: walk(1)
                case .decrement: walk(-1)
                @unknown default: break
                }
            }
            .accessibilityChartDescriptor(MeteogramAudioGraph(
                meteogram: parts.meteogram, timeZone: parts.page.timeZone, format: parts.page.format))
            .accessibilitySortPriority(2)
            .overlay {
                MeteogramSpokenMarks(
                    meteogram: parts.meteogram, timeZone: parts.page.timeZone, leadingWidth: stage.first,
                    plotWidth: CGFloat(parts.meteogram.end.timeIntervalSince(parts.meteogram.start) / 3600)
                        * stage.hourWidth)
                    .scaleEffect(x: layout.isMirrored ? -1 : 1)
                    .accessibilitySortPriority(1)
            }
    }

    /// The hour that is read, in whole sentences, with all that is written about it.
    private var spoken: String {
        guard let spot = selected ?? parts.pinned ?? parts.layout.spots.first, let reading = parts.reading(spot)
        else { return "" }
        return ([parts.spoken(at: spot.slot)] + reading.spokenRest).joined(separator: ". ")
    }

    private func walk(_ hours: Int) {
        walk.read(parts.layout.spot(hours, from: selected?.slot)?.slot ?? 0)
    }

    private func read(_ x: CGFloat?) {
        let spot = x.flatMap { parts.layout.spot(at: parts.layout.x($0)) }
        let hour = spot?.slot ?? 0
        if hour != walk.hour { walk.read(hour) }
    }
}

/// Reads from the first touch on, as long as the finger is down. On a page that scrolls it has to rest a
/// moment first; without that the finger scrolls.
private struct GraphTouch: ViewModifier {
    let isHeldFirst: Bool
    let read: (CGFloat?) -> Void

    @GestureState private var isReading = false

    func body(content: Content) -> some View {
        if isHeldFirst {
            #if os(iOS)
            content.gesture(GraphHold(read: read))
            #else
            // The pointer reads.
            content
            #endif
        } else {
            content
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($isReading) { _, state, _ in state = true }
                        .onChanged { read($0.location.x) })
                // Also when the system takes the finger away.
                .onChange(of: isReading) { if !isReading { read(nil) } }
        }
    }
}

#if os(iOS)
/// A finger that rests, then moves. SwiftUI's own long press keeps the page from scrolling, this one does not.
private struct GraphHold: UIGestureRecognizerRepresentable {
    let read: (CGFloat?) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0.25
        return press
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: read(context.converter.localLocation.x)
        default: read(nil)
        }
    }
}
#endif

// MARK: Around the chart

/// The credit, with the notes that belong to the whole page between its two ends.
struct GraphFoot: View {
    let page: GraphSubject
    let palette: Palette
    /// It stands under the place's name otherwise.
    var hasNote = true

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let credit = WeatherCreditView(
            credit: page.credit, isCompact: true, palette: palette,
            font: page.wide == nil ? .footnote : .wide(.footnote))
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                notes
                credit
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        } else {
            credit.overlay {
                // In the middle of the page, or else in the middle between the two ends.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 18) { notes }.fixedSize().padding(.horizontal, link + 12)
                    HStack(spacing: 18) { notes }
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.leading, mark + 12)
                        .padding(.trailing, link + 12)
                }
            }
        }
    }

    /// The two ends of the credit: the mark, and the longer link.
    private var mark: CGFloat { GraphType(typeSize).small * 5.9 }
    private var link: CGFloat {
        GraphFont(size: GraphType(typeSize).small, weight: .regular).width(String(localized: "Other data sources"))
    }

    @ViewBuilder private var notes: some View {
        if hasNote, let note = page.localTimeNote {
            Text(note).font(page.wide == nil ? .footnote : .wide(.footnote)).foregroundStyle(Color(palette.ink2))
        }
        #if SAMPLE_WEATHER
        SampleLabel(font: page.wide == nil ? .footnote : .wide(.footnote))
        #endif
    }
}

/// Without hours there is nothing to draw, but the way back and the credit stay.
struct GraphMissing: View {
    let page: GraphSubject
    let palette: Palette
    let size: CGSize
    let margin: PageSides
    let top, bottom: CGFloat
    let close: () -> Void

    var body: some View {
        // In the largest texts it can be higher than the window.
        ScrollView { content }
            .scrollBounceBehavior(.basedOnSize)
            .clipped()
            .padding(.top, top)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                if page.hasClose { CloseButton(palette: palette, action: close) }
                Text(verbatim: page.placeName)
                    .font((page.wide == nil ? Font.title2 : .wide(.title)).weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            Text("No hourly forecast")
                .font(page.wide == nil ? .body : .wide(.body))
                .foregroundStyle(Color(palette.ink2))
            Spacer(minLength: 0)
            GraphFoot(page: page, palette: palette)
        }
        .padding(margin.inward)
        .padding(.top, max(14 - top, 4))
        .padding(.bottom, max(2, bottom))
        .frame(width: size.width, alignment: .topLeading)
        .frame(minHeight: size.height - top, alignment: .topLeading)
    }
}
