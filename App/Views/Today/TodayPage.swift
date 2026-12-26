import SwiftUI
import WeatherFrogKit

/// The weather of one place on a phone-sized window: the sky with the number, and over it the sheet with
/// everything else, held by the frog.
struct TodayPage: View {
    let weather: WeatherModel
    let credit: CreditModel.Credit
    let window: WindowState
    let sounds: FrogSounds

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            // Hours that are over go when the hour turns, with or without a new answer.
            TimelineView(QuarterHours()) { context in
                if let moment = Moment(weather: weather, credit: credit, now: context.date + AppClock.offset) {
                    TodayScreen(
                        moment: moment, weather: weather, window: window, sounds: sounds,
                        size: CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom),
                        safeTop: insets.top)
                        // Another place starts at the top.
                        .id(moment.place.id)
                }
            }
            .ignoresSafeArea()
        }
    }
}

private struct TodayScreen: View {
    let moment: Moment
    let weather: WeatherModel
    let window: WindowState
    let sounds: FrogSounds
    let size: CGSize
    let safeTop: CGFloat

    @State private var header: CGFloat = 82
    @State private var title = CGSize(width: 0, height: 26)
    @State private var saying = CGSize.zero
    @State private var reach = CGSize(width: 62, height: 56)
    @State private var cache = TemperatureFigureCache()
    @State private var position: ScrollPosition
    @State private var jump: DayJump?
    @State private var isRefreshing = false
    /// The page without weather that stood here before. This one begins where that one's rim was.
    @State private var arrival: Arrival?
    @State private var hasArrived = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.weatherFormat) private var format
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    init(
        moment: Moment, weather: WeatherModel, window: WindowState, sounds: FrogSounds, size: CGSize, safeTop: CGFloat
    ) {
        self.moment = moment
        self.weather = weather
        self.window = window
        self.sounds = sounds
        self.size = size
        self.safeTop = safeTop
        let rest = window.todayRest.flatMap { $0.place == moment.place.id ? $0 : nil }
        _position = State(initialValue: rest.map { ScrollPosition(y: $0.offset) } ?? ScrollPosition(edge: .top))
        // A page that opens further down has its rim elsewhere.
        let isFurtherDown = rest.map { $0.offset > 0.5 } == true
        _arrival = State(initialValue: isFurtherDown
            ? nil : Arrival(in: window, place: moment.place.id, name: moment.placeName))
    }

    private var isHeld: Bool { arrival != nil && !hasArrived }

    var body: some View {
        let scenery = moment.scenery
        let mood = scenery.map { FrogMood($0.backdrop) } ?? .awake
        let sky = PageSky.weather(scenery?.backdrop ?? .cloud)
        let palette = sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let page = Stage(
            size: size, safeTop: safeTop, header: header, title: title.height,
            hasLargeText: typeSize.isAccessibilitySize)
        // The largest sizes show high and low on the sheet; beside the number the frog would sit on them.
        let range = page.hasLargeText ? nil : moment.range
        let figures = figures(isBesideRange: range != nil, on: page)
        let rest = page.under(figures.big)
        let stage = arrival.map { isHeld && !reduceMotion ? $0.begin(rest) : rest } ?? rest
        ScrollView {
            rows(stage, palette)
                .opacity(isHeld ? 0 : 1)
                .mask(alignment: .top) { RowFade(stage: stage) }
                .padding(.top, stage.rim)
                .frame(width: size.width, alignment: .top)
                .frame(minHeight: stage.pageHeight, alignment: .top)
                // Behind and in front, not beside: the layers are held against the scrolling and must not
                // make the page longer.
                .background(alignment: .topLeading) {
                    TodaySky(
                        moment: moment, trouble: weather.trouble, figures: figures, range: range,
                        arrival: arrival, isHeld: isHeld, isRefreshing: isRefreshing, isFrogAway: window.isFrogOnSheet,
                        isCovered: window.isCovered, stage: stage, palette: palette,
                        format: format, header: $header, title: $title, saying: $saying, reach: $reach)
                }
                .overlay(alignment: .topLeading) {
                    TodayFrog(
                        mood: mood, window: window, sounds: sounds, hasWarnings: moment.hasWarnings,
                        hasSnow: scenery?.falling == .snow, isResting: window.isCovered, stage: stage, palette: palette)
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
                place: moment.place.id, offset: context.geometry.contentOffset.y, travel: stage.travel)
        }
        .onChange(of: stage.travel) { _, travel in
            // The rim stays pinned when the words above it take more or less room.
            guard let rest = window.todayRest, rest.place == moment.place.id, rest.offset >= rest.travel - 1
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
        .background(Color(palette.paper))
        .clipped()
        // Once the sky before is gone.
        .clockScheme(arrival?.from.sky.palette(isDark: colorScheme == .dark).clock ?? palette.clock)
        .departs(
            window,
            as: Departure(sky: sky, words: SceneWords(name: moment.placeName), place: moment.place.id),
            under: isHeld ? arrival?.from.sky ?? sky : sky)
        .task {
            guard let arrival else { return }
            if arrival.from.sign != nil { Spoken.announce(spokenArrival) }
            await Arrival.isLaidOut()
            withAnimation(.arrives) { hasArrived = true } completion: { self.arrival = nil }
        }
        .onChange(of: weather.trouble) { _, trouble in
            if let trouble { Spoken.announce(String(localized: trouble.sentence)) }
        }
    }

    private var spokenArrival: String {
        Spoken.arrival(
            place: moment.placeName, condition: moment.headline.map { String(localized: $0.condition.name) },
            temperature: moment.headline.map { format.spokenTemperature($0.temperature) })
    }

    /// The number, as high as its line allows. In a language that runs from the right its ring is on the side
    /// of high and low.
    private func figures(isBesideRange: Bool, on stage: Stage) -> TemperatureFigures {
        let beside = isBesideRange ? 6 + reach.width : 0
        let isMirrored = layoutDirection == .rightToLeft
        return cache.figures(
            moment.headline.map { format.temperature($0.temperature) }, height: stage.figureRoom,
            line: isMirrored ? stage.line - beside : stage.line, beside: isMirrored ? 0 : beside)
    }

    private func scroll(to offset: CGFloat, on stage: Stage) {
        withAnimation(reduceMotion ? nil : .smooth) { position.scrollTo(y: offset) }
        // Without an animation the page is there at once, and no scroll phase tells of its rest.
        window.todayRest = TodayRest(place: moment.place.id, offset: offset, travel: stage.travel)
    }

    private func rows(_ stage: Stage, _ palette: Palette) -> some View {
        @Bindable var window = window
        return TodayRows(
            moment: moment, stage: stage, palette: palette, format: format, jump: jump,
            showsWarnings: $window.isShowingWarnings
        ) { day, hours in
            jump = DayJump(day: day)
            scroll(to: stage.offset(showing: hours), on: stage)
        } reveal: { day in
            if let offset = stage.offset(revealing: day.frame, scrolled: day.scrolled) {
                scroll(to: offset, on: stage)
            }
        }
    }
}

extension Moment {
    /// `nil` while the place has no valid weather.
    @MainActor
    init?(weather: WeatherModel, credit: CreditModel.Credit, now: Date) {
        guard case .forecast(let forecast) = weather.state, let place = weather.place else { return nil }
        self.init(
            forecast: forecast, timeZone: place.timeZone(startOfDay: forecast.days?.value.first?.date), now: now,
            place: place, warningsCheckedAt: weather.warningsCheckedAt, credit: credit)
    }

    /// The sky of now, or of the whole day when nothing is known of now.
    var scenery: Scenery? {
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

/// What lies behind the rows: the sky, the number and the words, and the sheet that rises over them.
private struct TodaySky: View {
    let moment: Moment
    /// Why there is nothing newer than this.
    let trouble: ForecastError?
    let figures: TemperatureFigures
    let range: DayRange?
    let arrival: Arrival?
    /// The page still stands as the one before it.
    let isHeld: Bool
    /// The system's wheel turns at the end of the name's line.
    let isRefreshing: Bool
    /// A raised sheet has him, and his shadow.
    let isFrogAway: Bool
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
        let falling = moment.scenery?.falling ?? .none
        ZStack(alignment: .topLeading) {
            SkyView(fields: palette.sky, ratio: stage.skyHeight / stage.rim)
                .frame(width: stage.size.width, height: stage.skyHeight)
                .follows { motion.sky($0) }
            // Not on the sky, which is pushed together and would flatten every drop.
            FallingView(
                falling: falling, gust: moment.headline?.wind.push ?? 0, quiet: quiet, isCovered: isCovered)
                .frame(width: stage.size.width, height: stage.skyHeight)
                .follows { _ in Pose() }
            if falling == .rain {
                Splashes(isCovered: isCovered)
                    .frame(width: stage.size.width)
                    .follows { Pose(y: motion.rim($0) - Splashes.edge) }
                    .opacity(isHeld ? 0 : 1)
            }
            if let arrival {
                DepartingSky(arrival: arrival, isHeld: isHeld, stage: stage)
                    .departing(!isHeld)
            }
            // The words come first for VoiceOver, too.
            TodayHeader(
                name: moment.placeName, words: words, trouble: trouble, isRefreshing: isRefreshing, stage: stage,
                palette: palette, height: $header, title: $title, saying: $saying)
                .opacity(isHeld ? 0 : 1)
            TodayNumber(
                temperature: moment.headline?.temperature, figures: figures, range: range, stage: stage,
                palette: palette, format: format, reach: $reach)
                .opacity(isHeld ? 0 : 1)
            SheetView(stage: stage, palette: sheetPalette, isFrogAwake: true)
                .animation(.easeOut(duration: 0.2), value: isFrogAway)
                .follows { motion.sheet($0) }
            if let arrival {
                DepartingSheet(arrival: arrival, stage: stage)
                    .departing(!isHeld)
            }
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
        if moment.headline != nil || trouble != nil {
            places.append(line(saying, endingAt: stage.headerTop + stage.header))
        }
        if range != nil {
            let pose = Motion(stage: stage).reach(reach, beside: figures.big, isMirrored: isMirrored)(0)
            places.append(CGRect(origin: CGPoint(x: pose.x, y: pose.y), size: reach))
        }
        return places
    }

    private var words: TodayWords? {
        moment.headline.map {
            TodayWords(
                forecast: moment.forecast, headline: $0, now: moment.now, timeZone: moment.timeZone, format: format)
        }
    }

    /// The frog's shadow falls on the warning then, see `TodayFrog`.
    private var sheetPalette: Palette {
        var palette = palette
        if moment.hasWarnings || isFrogAway { palette.castOpacity = 0 }
        return palette
    }
}

/// The frog in front of the rows, whose fingers they pass under.
struct TodayFrog: View {
    let mood: FrogMood
    let window: WindowState
    let sounds: FrogSounds
    let hasWarnings: Bool
    let hasSnow: Bool
    let isResting: Bool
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
            if hasWarnings, !window.isFrogOnSheet {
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
                .pageFrog(window)
                .follows { motion.frog($0) }
        }
    }
}

/// Hides the rows under the frog's fingers once the rim is pinned.
struct RowFade: View {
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
