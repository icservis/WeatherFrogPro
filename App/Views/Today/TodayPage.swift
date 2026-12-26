import SwiftUI
import WeatherFrogKit

/// The weather of one place on a phone-sized window: the sky with the number, and over it the sheet with
/// everything else, held by the frog.
struct TodayPage: View {
    let weather: WeatherModel
    let credit: CreditModel.Credit
    let window: WindowState
    /// Set while "My location" is chosen and there is no position yet.
    let search: LocationModel?
    let sounds: FrogSounds

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            // Hours that are over go when the hour turns, with or without a new answer.
            TimelineView(QuarterHours()) { context in
                TodayScreen(
                    weather: weather, credit: credit, window: window, search: search, sounds: sounds,
                    size: CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom),
                    safeTop: insets.top, now: context.date + AppClock.offset)
                    // Another place starts at the top.
                    .id(weather.place?.id)
            }
            .ignoresSafeArea()
        }
        .modifier(OwnAppearance())
    }
}

private struct TodayScreen: View {
    let weather: WeatherModel
    let credit: CreditModel.Credit
    let window: WindowState
    let search: LocationModel?
    let sounds: FrogSounds
    let size: CGSize
    let safeTop: CGFloat
    let now: Date

    @State private var header: CGFloat = 82
    @State private var title = CGSize(width: 0, height: 26)
    @State private var saying = CGSize.zero
    @State private var reach = CGSize(width: 62, height: 56)
    @State private var cache = TemperatureFigureCache()
    @State private var showsWarnings = false
    @State private var position: ScrollPosition
    @State private var jump: DayJump?
    @State private var isRefreshing = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.weatherFormat) private var format
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    init(
        weather: WeatherModel, credit: CreditModel.Credit, window: WindowState, search: LocationModel?,
        sounds: FrogSounds, size: CGSize, safeTop: CGFloat, now: Date
    ) {
        self.weather = weather
        self.credit = credit
        self.window = window
        self.search = search
        self.sounds = sounds
        self.size = size
        self.safeTop = safeTop
        self.now = now
        let rest = window.todayRest.flatMap { $0.place == weather.place?.id ? $0 : nil }
        _position = State(initialValue: rest.map { ScrollPosition(y: $0.offset) } ?? ScrollPosition(edge: .top))
    }

    var body: some View {
        let moment = moment
        let scenery = moment?.scenery
        let mood = mood(under: scenery?.backdrop)
        let palette = Palette(
            scenery?.backdrop ?? .cloud, isDark: colorScheme == .dark,
            hasIncreasedContrast: contrast == .increased)
        let page = Stage(
            size: size, safeTop: safeTop, header: header, title: title.height,
            hasLargeText: typeSize.isAccessibilitySize)
        // The largest sizes show high and low on the sheet; beside the number the frog would sit on them.
        let range = page.hasLargeText ? nil : moment?.range
        let figures = figures(moment, isBesideRange: range != nil, on: page)
        let stage = moment == nil ? page : page.under(figures.big)
        ScrollView {
            rows(moment, stage, palette)
                .mask(alignment: .top) { RowFade(stage: stage) }
                .padding(.top, stage.rim)
                .frame(width: size.width, alignment: .top)
                .frame(minHeight: stage.pageHeight, alignment: .top)
                // Behind and in front, not beside: the layers are held against the scrolling and must not
                // make the page longer.
                .background(alignment: .topLeading) {
                    TodaySky(
                        moment: moment, name: name, figures: figures, range: range,
                        isFrogAwake: mood != .asleep, isCovered: isCovered, stage: stage, palette: palette,
                        format: format, header: $header, title: $title, saying: $saying, reach: $reach)
                }
                .overlay(alignment: .topLeading) {
                    TodayFrog(
                        mood: mood, isResting: isCovered, sounds: sounds, hasWarnings: moment?.hasWarnings == true,
                        hasSnow: scenery?.falling == .snow, stage: stage, palette: palette)
                }
                .rimPage()
                .coordinateSpace(.named(TodaySpace()))
        }
        .scrollPosition($position)
        .scrollTargetBehavior(RimStop(travel: stage.travel))
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        // Not with every offset: while a window turns, the page is laid out without its insets for a moment.
        .onScrollPhaseChange { _, phase, context in
            guard phase == .idle else { return }
            window.todayRest = TodayRest(
                place: weather.place?.id, offset: context.geometry.contentOffset.y, travel: stage.travel)
        }
        .onChange(of: stage.travel) { _, travel in
            // The rim stays pinned when the words above it take more or less room.
            guard let rest = window.todayRest, rest.place == weather.place?.id, rest.offset >= rest.travel - 1
            else { return }
            position.scrollTo(y: rest.offset + travel - rest.travel)
        }
        .refreshable {
            sounds.play(.drip)
            isRefreshing = true
            await weather.refresh()
            isRefreshing = false
        }
        .frame(width: size.width, height: size.height)
        // The system's own turns behind the sky.
        .overlay(alignment: .topTrailing) {
            if isRefreshing {
                ProgressView { Text("Loading the weather…") }
                    .labelsHidden()
                    .tint(Color(palette.words))
                    .controlSize(.small)
                    .padding(.top, stage.headerTop + 4)
                    .padding(.trailing, Stage.margin)
            }
        }
        .overlay(alignment: .bottom) {
            TodayFoot(window: window, hasChart: moment?.hours.isEmpty == false, palette: palette)
        }
        .background(Color(palette.paper))
        .clipped()
        .modifier(ChartOverPage(moment: moment, window: window))
        .clockScheme(palette.words.isLight ? .dark : .light)
    }

    private var moment: Moment? {
        guard search == nil, case .forecast(let forecast) = weather.state, let place = weather.place else { return nil }
        return Moment(
            forecast: forecast, timeZone: place.timeZone(startOfDay: forecast.days?.value.first?.date), now: now,
            place: place, warningsCheckedAt: weather.warningsCheckedAt, credit: credit)
    }

    /// Nobody sees the rain then.
    private var isCovered: Bool {
        window.isFinding || window.isShowingSettings || showsWarnings || window.page != .today
    }

    /// The number, as high as its line allows. In a language that runs from the right its ring is on the side
    /// of high and low.
    private func figures(_ moment: Moment?, isBesideRange: Bool, on stage: Stage) -> TemperatureFigures {
        let beside = isBesideRange ? 6 + reach.width : 0
        let isMirrored = layoutDirection == .rightToLeft
        return cache.figures(
            moment?.headline.map { format.temperature($0.temperature) }, height: stage.figureRoom,
            line: isMirrored ? stage.line - beside : stage.line, beside: isMirrored ? 0 : beside)
    }

    private var name: String {
        search == nil ? weather.place.map(PlaceText.name) ?? "WeatherFrog" : String(localized: "My location")
    }

    /// Without weather he sleeps. While it is on its way he looks out for it.
    private func mood(under backdrop: Backdrop?) -> FrogMood {
        if search == nil, case .failed = weather.state { .asleep } else { backdrop.map(FrogMood.init) ?? .awake }
    }

    private func scroll(to offset: CGFloat, on stage: Stage) {
        withAnimation(reduceMotion ? nil : .smooth) { position.scrollTo(y: offset) }
        // Without an animation the page is there at once, and no scroll phase tells of its rest.
        window.todayRest = TodayRest(place: weather.place?.id, offset: offset, travel: stage.travel)
    }

    @ViewBuilder private func rows(_ moment: Moment?, _ stage: Stage, _ palette: Palette) -> some View {
        if let moment {
            TodayRows(
                moment: moment, stage: stage, palette: palette, format: format, jump: jump,
                showsWarnings: $showsWarnings
            ) { day, hours in
                jump = DayJump(day: day)
                scroll(to: stage.offset(showing: hours), on: stage)
            } reveal: { day in
                if let offset = stage.offset(revealing: day.frame, scrolled: day.scrolled) {
                    scroll(to: offset, on: stage)
                }
            }
        } else {
            NoWeatherRows(weather: weather, window: window, search: search, palette: palette)
        }
    }
}

private struct ChartOverPage: ViewModifier {
    let moment: Moment?
    let window: WindowState

    @Environment(\.weatherFormat) private var format

    func body(content: Content) -> some View {
        let isShown = Binding {
            window.page == .chart && moment != nil
        } set: { isShown in
            if !isShown, window.page == .chart { window.page = .today }
        }
        #if os(iOS)
        content.fullScreenCover(isPresented: isShown) { chart }
        #else
        content.sheet(isPresented: isShown) { chart }
        #endif
    }

    private var chart: some View {
        moment.map { moment in
            GraphPage(
                placeName: moment.placeName, forecast: moment.forecast, timeZone: moment.timeZone, now: moment.now,
                format: format, credit: moment.credit, localTimeNote: moment.localTimeNote
            ) { window.page = .today }
        }
        #if os(macOS)
        .frame(minWidth: 340, idealWidth: 760, minHeight: 380, idealHeight: 440)
        #endif
        .modifier(OwnAppearance(isPresented: true))
    }
}

extension Moment {
    /// The sky of now, or of the whole day when nothing is known of now.
    fileprivate var scenery: Scenery? {
        headline.map { Scenery(condition: $0.condition, temperature: $0.temperature, isDaylight: $0.isDaylight) }
            ?? today.map { Scenery(day: $0) }
    }

    fileprivate var today: DayForecast? { days.first.flatMap { isToday($0) ? $0.forecast : nil } }

    fileprivate var range: DayRange? { today.map { DayRange(high: $0.high, low: $0.low) } }

    fileprivate var hasWarnings: Bool { forecast.warnings?.value.warnings.isEmpty == false }
}

extension Stage {
    /// The rim hangs under the number, so a lower one brings it up.
    fileprivate func under(_ figure: TemperatureFigure) -> Stage {
        var stage = self
        stage.figure = figure.height
        return stage
    }
}

extension LinearColor {
    /// Reads as white, so what lies behind it is dark.
    fileprivate var isLight: Bool { 0.2126 * red + 0.7152 * green + 0.0722 * blue > 0.5 }
}

/// What lies behind the rows: the sky, the number and the words, and the sheet that rises over them.
private struct TodaySky: View {
    let moment: Moment?
    let name: String
    let figures: TemperatureFigures
    let range: DayRange?
    let isFrogAwake: Bool
    let isCovered: Bool
    let stage: Stage
    let palette: Palette
    let format: WeatherFormat
    @Binding var header: CGFloat
    @Binding var title: CGSize
    @Binding var saying: CGSize
    @Binding var reach: CGSize

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        let motion = Motion(stage: stage)
        let falling = moment?.scenery?.falling ?? .none
        ZStack(alignment: .topLeading) {
            SkyView(fields: palette.sky, ratio: stage.skyHeight / stage.rim)
                .frame(width: stage.size.width, height: stage.skyHeight)
                .follows { motion.sky($0) }
            // Not on the sky, which is pushed together and would flatten every drop.
            FallingView(
                falling: falling, gust: moment?.headline?.wind.push ?? 0, quiet: quiet, isCovered: isCovered)
                .frame(width: stage.size.width, height: stage.skyHeight)
                .follows { _ in Pose() }
            if falling == .rain {
                Splashes(isCovered: isCovered)
                    .frame(width: stage.size.width)
                    .follows { Pose(y: motion.rim($0) - Splashes.edge) }
            }
            // The words come first for VoiceOver, too.
            TodayHeader(
                name: name, words: words, stage: stage, palette: palette, height: $header, title: $title,
                saying: $saying)
            if let moment {
                TodayNumber(
                    temperature: moment.headline?.temperature, figures: figures, range: range, stage: stage,
                    palette: palette, format: format, reach: $reach)
            }
            SheetView(stage: stage, palette: sheetPalette, isFrogAwake: isFrogAwake)
                .follows { motion.sheet($0) }
        }
    }

    /// Where words stand while the page is at rest. They are gone before they get far from there.
    private var quiet: [CGRect] {
        let isMirrored = layoutDirection == .rightToLeft
        func line(_ size: CGSize, endingAt foot: CGFloat) -> CGRect {
            let x = isMirrored ? stage.size.width - Stage.margin - size.width : Stage.margin
            return CGRect(origin: CGPoint(x: x, y: foot - size.height), size: size)
        }
        var places = stage.systemSigns
        places.append(line(title, endingAt: stage.headerTop + title.height))
        if moment?.headline != nil { places.append(line(saying, endingAt: stage.headerTop + stage.header)) }
        if range != nil {
            let pose = Motion(stage: stage).reach(reach, beside: figures.big, isMirrored: isMirrored)(0)
            places.append(CGRect(origin: CGPoint(x: pose.x, y: pose.y), size: reach))
        }
        return places
    }

    private var words: TodayWords? {
        moment.flatMap { moment in
            moment.headline.map {
                TodayWords(
                    forecast: moment.forecast, headline: $0, now: moment.now, timeZone: moment.timeZone, format: format)
            }
        }
    }

    /// The frog's shadow falls on the warning then, see `TodayFrog`.
    private var sheetPalette: Palette {
        var palette = palette
        if moment?.hasWarnings == true { palette.castOpacity = 0 }
        return palette
    }
}

/// The frog in front of the rows, whose fingers they pass under.
private struct TodayFrog: View {
    let mood: FrogMood
    let isResting: Bool
    let sounds: FrogSounds
    let hasWarnings: Bool
    let hasSnow: Bool
    let stage: Stage
    let palette: Palette

    var body: some View {
        let motion = Motion(stage: stage)
        ZStack(alignment: .topLeading) {
            // What has scrolled up behind the header cannot be seen and must not be pressed there.
            Color.clear
                .frame(width: stage.size.width, height: stage.pin + 14)
                .contentShape(.rect)
                .accessibilityHidden(true)
                .follows { _ in Pose() }
            if hasWarnings {
                Color.clear
                    .frame(width: stage.size.width, height: 100)
                    .overlay(alignment: .topLeading) {
                        EdgeFrogShadow(isAwake: mood != .asleep, size: stage.frogSize, palette: palette)
                            .follows(isNested: true) { motion.frogShadow($0) }
                    }
                    .clipShape(.rect(
                        topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
                    .allowsHitTesting(false)
                    .follows { motion.sheet($0) }
            }
            if hasSnow {
                LyingSnow()
                    .frame(width: stage.size.width)
                    .follows { Pose(y: motion.rim($0) - LyingSnow.edge) }
            }
            LivingFrog(mood: mood, isResting: isResting, size: stage.frogSize, sounds: sounds)
                .follows { motion.frog($0) }
        }
    }
}

/// Hides the rows under the frog's fingers once the rim is pinned.
private struct RowFade: View {
    let stage: Stage

    var body: some View {
        let travel = stage.travel
        VStack(spacing: 0) {
            Color.clear.frame(height: 14)
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 13)
            // Always as long as the page that can be seen.
            Color.black
        }
        .frame(height: stage.size.height + 60)
        .follows(isNested: true) { scrolled in
            // It comes down with the first points, so that nothing is cut while the sheet still rises.
            let past = max(0, scrolled - travel)
            return Pose(y: past - 27 * (1 - min(1, past / 30)))
        }
    }
}

/// The buttons over the foot, and the paper that hides the rows behind them.
private struct TodayFoot: View {
    let window: WindowState
    let hasChart: Bool
    let palette: Palette

    var body: some View {
        let paper = Color(palette.paper)
        LinearGradient(
            stops: [
                .init(color: paper.opacity(0), location: 0), .init(color: paper.opacity(0.9), location: 0.26),
                .init(color: paper, location: 0.38),
            ],
            startPoint: .top, endPoint: .bottom)
            .frame(height: 84)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                FloatingCapsule(items: items, palette: palette)
                    .padding(.bottom, 27)
            }
            #if SAMPLE_WEATHER
            .overlay(alignment: .bottom) { SampleLabel().padding(.bottom, 93) }
            #endif
    }

    private var items: [FloatingCapsule.Item] {
        let places = FloatingCapsule.Item(title: Text("Places"), symbol: "list.bullet") { window.page = .places }
        let chart = FloatingCapsule.Item(title: Text("Chart"), symbol: "chart.xyaxis.line") { window.page = .chart }
        let find = FloatingCapsule.Item(title: Text("Find a town"), symbol: "magnifyingglass") {
            window.isFinding = true
        }
        return hasChart ? [places, chart, find] : [places, find]
    }
}
