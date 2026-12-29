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
                        safeTop: insets.top, sides: PageSides(insets))
                        // Another place starts at the top.
                        .id(moment.place.id)
                        .transition(.identity)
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
    let sides: PageSides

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
    @State private var renewal = WeatherRenewal<ToldOnSky>()
    /// Among those that arrive.
    @State private var id = UUID()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.weatherFormat) private var format
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection

    init(
        moment: Moment, weather: WeatherModel, window: WindowState, sounds: FrogSounds, size: CGSize, safeTop: CGFloat,
        sides: PageSides
    ) {
        self.moment = moment
        self.weather = weather
        self.window = window
        self.sounds = sounds
        self.size = size
        self.safeTop = safeTop
        self.sides = sides
        let rest = window.todayRest.flatMap { $0.place == moment.place.id ? $0 : nil }
        _position = State(initialValue: rest.map { ScrollPosition(y: $0.offset) } ?? ScrollPosition(edge: .top))
        // A page that opens further down has its rim elsewhere.
        let isFurtherDown = rest.map { $0.offset > 0.5 } == true
        _arrival = State(initialValue: isFurtherDown
            ? nil : Arrival(in: window, place: moment.place.id, name: moment.placeName))
    }

    private var isHeld: Bool { arrival != nil && !hasArrived }

    var body: some View {
        let seen = moment.skyWeather(format)
        let fade = WeatherFade(to: moment.headline, sky: seen)
        let words = moment.words(format)
        let scenery = seen.map(Scenery.init)
        let mood = scenery.map { FrogMood($0.backdrop) } ?? .awake
        let sky = PageSky.weather(scenery?.backdrop ?? .cloud)
        let palette = sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let page = Stage(
            size: size, safeTop: safeTop, sides: sides, header: header, title: title.height,
            hasLargeText: typeSize.isAccessibilitySize)
        // The largest sizes show high and low on the sheet; beside the number the frog would sit on them.
        let range = page.hasLargeText ? nil : moment.range
        let figures = figures(isBesideRange: range != nil, on: page)
        let rest = page.under(
            figures.big, beside: range == nil ? nil : reach, isMirrored: layoutDirection == .rightToLeft)
        let glide = glide(to: ToldOnSky(words: words, number: figures.big.signs, range: range), fade)
        let stage = arrival.map {
            isHeld && !reduceMotion ? $0.begin(rest, isMirrored: layoutDirection == .rightToLeft) : rest
        } ?? rest
        // Composed for the page as it will stand, so that no cloud has to follow the rim there.
        let room = room(rest, figures, hasRange: range != nil)
        let scene = seen.map {
            SkyScene(
                weather: $0, isDark: palette.isDark, stage: stage, number: figures.big, room: room,
                // On its way from the places it lies under the flight, which shows the same sky.
                isCovered: window.isCovered || window.isTurning, isCalm: contrast == .increased)
        }
        ScrollView {
            rows(stage, palette)
                // They are only carried along.
                .transaction(value: rest.rim) { $0.animation = nil }
                .opacity(isHeld ? 0 : 1)
                .mask(alignment: .top) { RowFade(stage: stage) }
                // They rise with the sheet in one piece, not each on its own way through the others.
                .geometryGroup()
                .padding(.top, stage.rim)
                .frame(width: size.width, alignment: .top)
                .frame(minHeight: stage.pageHeight, alignment: .top)
                // Behind and in front, not beside: the layers are held against the scrolling and must not
                // make the page longer.
                .background(alignment: .topLeading) {
                    TodaySky(
                        moment: moment, words: words, trouble: weather.trouble, figures: figures, range: range,
                        arrival: arrival, isHeld: isHeld, isRefreshing: isRefreshing, isFrogAway: window.isFrogOnSheet,
                        stage: stage, palette: palette, scene: scene,
                        format: format, header: $header, title: $title, saying: $saying, reach: $reach)
                }
                .overlay(alignment: .topLeading) {
                    TodayFrog(
                        mood: mood, window: window, sounds: sounds, hasWarnings: moment.hasWarnings,
                        isResting: window.isCovered, stage: stage, palette: palette, scene: scene, isHeld: isHeld)
                        .accessibilitySortPriority(1)
                }
                .animation(glide, value: rest.rim)
                .coordinateSpace(.named(TodaySpace()))
                .rimPage()
        }
        .scrollPosition($position)
        .scrollTargetBehavior(RimStop(travel: stage.travel))
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .scrollClipDisabled(!sides.isEmpty)
        .rimWindow()
        // Not with every offset: while a window turns, the page is laid out without its insets for a moment.
        .onScrollPhaseChange { _, phase, context in
            // Until it has arrived it stands where another place was left.
            guard phase == .idle, !isHeld else { return }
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
        .padding(sides.inward)
        .background { Color(palette.paper).recolors() }
        .clipped()
        .environment(\.weatherFade, fade)
        // Once the sky before is gone.
        .clockScheme(arrival?.from.sky.palette(isDark: colorScheme == .dark).clock ?? palette.clock)
        .departs(
            window,
            as: Departure(
                sky: sky, words: SceneWords(name: moment.placeName), place: moment.place.id,
                air: seen.map { SkyStand(weather: $0, room: room) }),
            under: isHeld ? arrival?.from.sky ?? sky : sky)
        .onAppear { if arrival != nil { window.arriving.insert(id) } }
        .onDisappear { window.arriving.remove(id) }
        .task {
            guard let arrival else { return }
            if arrival.from.sign != nil, !window.isShowingRoad { Spoken.announce(moment.spokenArrival(format)) }
            await Arrival.isLaidOut()
            withAnimation(.arrives) { hasArrived = true } completion: {
                self.arrival = nil
                window.arriving.remove(id)
            }
        }
        .onChange(of: weather.trouble) { _, trouble in
            if let trouble, !window.isShowingRoad { Spoken.announce(String(localized: trouble.sentence)) }
        }
    }

    /// Newer weather can take more or less room. The rim goes to its new place while it fades in, unless it is pinned:
    /// then the page is scrolled along at once.
    private func glide(to told: ToldOnSky, _ fade: WeatherFade) -> Animation? {
        renewal.follow(told, fade)
        let isPinned = window.todayRest.map { $0.place == moment.place.id && $0.offset >= $0.travel - 1 } ?? false
        return renewal.isRunning() && !isPinned && !reduceMotion ? WeatherFade.usual : nil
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

    private func room(_ stage: Stage, _ figures: TemperatureFigures, hasRange: Bool) -> SkyRoom {
        let isMirrored = layoutDirection == .rightToLeft
        let words = TodayWordSizes(
            title: title, saying: moment.headline != nil || weather.trouble != nil ? saying : nil,
            reach: hasRange ? reach : nil)
        return SkyRoom(
            stage, number: figures.big, quiet: stage.quiet(words, beside: figures.big, isMirrored: isMirrored),
            isMirrored: isMirrored)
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
            rest: window.rowsRest(for: moment.place.id), showsWarnings: $window.isShowingWarnings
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

/// What lies behind the rows: the sky, the number and the words, and the sheet that rises over them.
private struct TodaySky: View {
    let moment: Moment
    /// `nil` when there is no weather for now.
    let words: TodayWords?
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
    let stage: Stage
    let palette: Palette
    /// The weather in the sky, `nil` while none is known.
    let scene: SkyScene?
    let format: WeatherFormat
    @Binding var header: CGFloat
    @Binding var title: CGSize
    @Binding var saying: CGSize
    @Binding var reach: CGSize

    var body: some View {
        let motion = Motion(stage: stage)
        ZStack(alignment: .topLeading) {
            if let scene {
                SkyAir(slot: .behind, scene: scene)
            } else {
                StageSky(fields: Palette(.cloud, isDark: palette.isDark).sky, stage: stage)
            }
            if let arrival {
                DepartingSky(arrival: arrival, isHeld: isHeld, stage: stage)
                    .departing(!isHeld)
            }
            // The words come first for VoiceOver, too, however far the page is scrolled.
            TodayHeader(
                name: moment.placeName, words: words, trouble: trouble,
                isRefreshing: isRefreshing, stage: stage,
                palette: palette, isHeld: isHeld, told: told, height: $header, title: $title, saying: $saying)
                .opacity(isHeld ? 0 : 1)
                .accessibilitySortPriority(3)
            TodayNumber(
                temperature: moment.headline?.temperature, figures: figures, range: range, stage: stage,
                palette: palette, format: format, reach: $reach)
                .animation(told) { $0.opacity(isHeld ? 0 : 1) }
                .accessibilitySortPriority(2)
            if let scene {
                SkyAir(slot: .front, scene: scene)
                    .opacity(isHeld ? 0 : 1)
            }
            SheetView(stage: stage, palette: sheetPalette, isFrogAwake: true)
                .recolors()
                .animation(.easeOut(duration: 0.2), value: isFrogAway)
                .follows { motion.sheet($0) }
            if let arrival {
                DepartingSheet(arrival: arrival, stage: stage)
                    .departing(!isHeld)
            }
        }
    }

    /// How the words and the number come: not over others that still go in their place.
    private var told: Animation { arrival?.words?.sentence == nil ? .arrives : .tells }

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
    let isResting: Bool
    let stage: Stage
    let palette: Palette
    var scene: SkyScene?
    /// The page still stands as the one before it.
    var isHeld = false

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
            if let scene {
                SkyAir(slot: .rim, scene: scene).departing(isHeld)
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
