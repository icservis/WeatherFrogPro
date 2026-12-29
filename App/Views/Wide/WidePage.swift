import SwiftUI
import WeatherFrogKit

/// The weather of one place in a wide window: one sky across it, the words and the number on it, and the sheet that
/// the frog holds. The places lie over it or beside it, see `WideRoot`.
struct WidePage: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    /// The window, without anything measured on the page.
    let frame: WideStage
    let now: Date
    /// A place that was found on the map.
    let choose: (Place) -> Void

    @State private var wordsHeight: CGFloat = 118
    @State private var lines: [CGRect] = []
    @State private var ranges = WideNumber.RangeSizes(
        large: CGSize(width: 62.6, height: 68), small: CGSize(width: 54.5, height: 54))
    @State private var warningsHeight: CGFloat?
    @State private var openDay: Date?
    @State private var cache = WideNumberCache()
    @State private var hold = WideHold()
    @State private var renewal = WeatherRenewal<ToldOnSky>()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weatherFormat) private var format
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let subject = PageSubject(
            weather: weather, credit: services.credit.credit, search: search, now: now,
            hasPlaces: !services.places.all.isEmpty)
        let moment = subject.moment
        let scene = moment != nil ? nil : subject.scene(
            isQuiet: hold.isQuiet(for: weather.place?.id), before: hold.rest?.sky ?? window.lastSky)
        let seen = moment?.skyWeather(format)
        let scenery = seen.map(Scenery.init)
        let mood = subject.mood(under: scenery?.backdrop)
        let sky = scene?.sky ?? .weather(scenery?.backdrop ?? .cloud)
        let palette = sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let stage = hold.stage(stage(moment), in: scene)
        let cover = window.wideCover(hasWeather: moment != nil)
        let words = lines.map { $0.offsetBy(dx: stage.start, dy: stage.wordsTop) }
        let range = moment?.range
        let number = hold.number(cache.number(
            moment?.headline.map { format.temperature($0.temperature) }, on: stage, ranges: range == nil ? nil : ranges,
            words: words, isFrost: scenery?.backdrop == .frost, isMirrored: layoutDirection == .rightToLeft),
            in: scene)
        // While nothing is told yet of a place, the sky stays as well.
        let shown = seen ?? (scene?.isQuiet == true && sky == hold.rest?.sky ? hold.rest?.weather : nil)
        let small = quiet(cover, moment, stage, words, number)
        let figure = CGRect(
            x: number.origin.x, y: number.origin.y, width: number.figure.width, height: number.figure.height)
        let told = moment?.words(format)
        let fade = fade(to: ToldOnSky(words: told, number: number.figure.signs, range: range), moment, seen)
        let place = cover == nil && moment != nil && !stage.isPushed ? inWindow(figure, stage) : .zero
        ZStack(alignment: .topLeading) {
            WideSky(
                weather: shown, count: hold.sky(isThere: shown != nil), calm: palette.sky,
                isDark: colorScheme == .dark, stage: stage,
                room: room(stage, words, number, hasRange: range != nil), small: small,
                number: place,
                // It reads from left to right in every language.
                figures: place.isEmpty || seen?.fall == SkyWeather.Fall.none
                    ? [] : number.figure.parts.map { $0.offsetBy(dx: place.minX, dy: place.minY) },
                isUnderChart: cover == .chart,
                // The chart has a sky of its own, which leaves this one only beside it.
                isCovered: isCovered || cover == .chart && !stage.hasPlacesOpen && !stage.isPushed)
            ZStack(alignment: .topLeading) {
                switch cover {
                case nil:
                    page(subject, moment, told, seen, scene, palette, mood, stage, number)
                case let cover?:
                    self.cover(cover, moment, seen, palette, mood, stage)
                }
            }
            .animation(.coverFades, value: cover)
            // Words that change on the way keep their place on the page.
            .geometryGroup()
            .offset(x: stage.origin + stage.push)
        }
        // From one thing that is told to the next. A page that keeps quiet changes nothing but the name.
        .animation(scene?.isQuiet == true ? nil : reduceMotion ? .departs : .arrives, value: scene?.turn)
        // What follows from the height of newer words goes to its place while they fade in.
        .animation(
            reduceMotion ? nil : hold.isTurning() ? .arrives : fade.glide, value: [wordsHeight, warningsHeight])
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        .background(alignment: .topLeading) { WideRangeRuler(range: range, format: format, sizes: $ranges) }
        .background { escape(stage, cover, hasWeather: moment != nil) }
        .background { Color(palette.paper).recolors() }
        .clipped()
        .environment(\.weatherFade, fade)
        .animation(reduceMotion ? nil : .placesSlide, value: stage.isPushed)
        // The weather of a place that was chosen fades in.
        .animation(scene == nil && !reduceMotion ? .coverFades : nil, value: scene?.isQuiet)
        .clockScheme(palette.words.isLight ? .dark : .light)
        .modifier(WideScenes(
            scene: scene, rest: WideHold.Rest(stage: stage, frogX: number.frogX, sky: sky, weather: shown),
            hold: hold, weather: weather, window: window, moment: moment, format: format))
        // The day that was open for this place when the window was as narrow as a phone.
        .onChange(of: weather.place?.id, initial: true) { _, id in
            openDay = id.flatMap { window.rowsRest(for: $0).day }
        }
        .onChange(of: openDay) { _, day in
            if let id = weather.place?.id { window.rowsRest(for: id).day = day }
        }
        .onChange(of: window.followed) { openDay = nil }
        // As in a window as narrow as a phone: opened anew the chart begins at Now.
        .onChange(of: window.page == .chart || window.layout == .chart, initial: true) { _, isOpen in
            if !isOpen { window.forgetHour() }
        }
        .onChange(of: stage.isPushed) { if stage.isPushed { openDay = nil } }
        // For the list, which has no sky of its own.
        .onChange(of: sky, initial: true) { window.pageSky = sky }
        .onChange(of: scene?.isQuiet == true ? nil : subject.placeID, initial: true) { _, id in
            if let id { window.skyPlace = id }
        }
    }

    /// Newer weather of the same place fades in. The first of another one is there at once.
    private func fade(to told: ToldOnSky, _ moment: Moment?, _ sky: SkyWeather?) -> WeatherFade {
        let place = weather.place?.id
        var fade = WeatherFade(to: moment?.headline, sky: sky, isSamePlace: hold.isShowing(place))
        fade.place = place
        renewal.follow(told, fade)
        fade.glide = renewal.isRunning() ? WeatherFade.rising : nil
        return fade
    }

    private func page(
        _ subject: PageSubject, _ moment: Moment?, _ words: TodayWords?, _ sky: SkyWeather?, _ scene: PageScene?,
        _ palette: Palette, _ mood: FrogMood, _ stage: WideStage, _ number: WideNumber
    ) -> some View {
        ZStack(alignment: .topLeading) {
            WideWords(
                name: subject.name, saying: scene?.sentence.map { String(localized: $0) },
                words: words, notes: moment.map(notes) ?? [],
                trouble: moment == nil ? nil : weather.trouble.map { String(localized: $0.sentence) },
                width: stage.wordsWidth, lines: $lines,
                // The rim does not go up for the moment in which there is only the name.
                height: scene?.isQuiet == true ? .constant(wordsHeight) : $wordsHeight)
                .foregroundStyle(Color(palette.words))
                .offset(x: stage.start, y: stage.wordsTop)
                .accessibilitySortPriority(9)
            if let moment {
                WideFigure(figure: number.figure, palette: palette)
                    .recolors()
                    .overlay(alignment: .topLeading) {
                        if let sky {
                            AirNumberSkin(weather: sky, number: number.figure, isCovered: isCovered, step: 120)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                    }
                    .stands(x: number.origin.x, y: number.origin.y, isStill: reduceMotion)
                    // One that goes stays where it stood, also when the next one is lower.
                    .fadesOver(number.figure.signs)
                    .opacity(stage.isPushed ? 0 : 1)
                    .accessibilityHidden(true)
                    .transition(.numbers)
                ReadingPlace(
                    size: CGSize(width: number.figure.width, height: number.figure.height), label: spoken(moment))
                    .offset(x: number.origin.x, y: number.origin.y)
                    .accessibilityHidden(moment.headline == nil)
                    .accessibilitySortPriority(8)
                if let range = moment.range {
                    WideRange(range: range, format: format, isSmall: number.isRangeSmall)
                        .foregroundStyle(Color(palette.range))
                        .recolors()
                        .dynamicTypeSize(...WideRange.largest)
                        .stands(x: number.range.x, y: number.range.y, isStill: reduceMotion)
                        .fadesOver([format.temperature(range.high), format.temperature(range.low)])
                        .opacity(stage.isPushed ? 0 : 1)
                        .accessibilityHidden(true)
                        .transition(.numbers)
                    ReadingPlace(size: number.isRangeSmall ? ranges.small : ranges.large, label: range.spoken(format))
                        .offset(x: number.range.x, y: number.range.y)
                        .accessibilitySortPriority(7)
                }
            } else if let sign = scene?.sign {
                WideSign(sign: sign, stage: stage, frogX: number.frogX, palette: palette, isResting: isCovered)
                    .opacity(stage.isPushed ? 0 : 1)
                    .id(sign)
                    .transition(.opacity)
            }
            WideTools(
                window: window, cover: nil, hasPlaces: subject.hasPlaces, hasChart: moment?.hours.isEmpty == false,
                stage: stage, palette: palette)
                .accessibilitySortPriority(6)
            if let sky {
                WideSplashes(weather: sky, width: stage.sheetWidth, isCovered: isCovered)
                    .stands(y: stage.rim - WideSplashes.edge, isStill: reduceMotion)
            }
            WideSheetFrame(
                weather: weather, window: window, search: search, sounds: services.sounds, moment: moment, scene: scene,
                hasPlaces: subject.hasPlaces, stage: stage, palette: palette, format: format,
                isFrogAwake: mood != .asleep, frogX: number.frogX, openDay: $openDay, warningsHeight: $warningsHeight)
                // Its parts have places of their own in the order that is read, or the mark would precede the hours.
                .stands(y: stage.rim, isStill: reduceMotion)
            LivingFrog(mood: mood, isResting: isCovered, size: stage.frogSize, sounds: services.sounds)
                .stands(x: number.frogX, y: stage.frogTop, isStill: reduceMotion)
        }
        .frame(width: stage.sheetWidth, height: stage.height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityHidden(stage.isPushed)
    }

    /// The chart or the map, with the button that closes it where the page has its buttons.
    private func cover(
        _ cover: WideCover, _ moment: Moment?, _ sky: SkyWeather?, _ palette: Palette, _ mood: FrogMood,
        _ stage: WideStage
    ) -> some View {
        ZStack(alignment: .topLeading) {
            switch cover {
            case .chart:
                if let moment {
                    WideChart(moment: moment, window: window, stage: stage, format: format) { window.close(.chart) }
                }
            case .map:
                WideMap(
                    services: services, window: window, start: weather.place?.coordinate, stage: stage,
                    palette: palette, mood: mood, weather: sky, isCovered: isCovered,
                    isSeen: window.attention != .hidden, choose: choose)
            }
            if window.canClose(cover) {
                WideTools(
                    window: window, cover: cover, hasPlaces: true, hasChart: false, stage: stage, palette: palette)
            }
        }
        .frame(width: stage.sheetWidth, height: stage.height, alignment: .topLeading)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityHidden(stage.isPushed)
    }

    /// The page with what is measured on it.
    private func stage(_ moment: Moment?) -> WideStage {
        var stage = frame
        stage.wordsFoot = stage.wordsTop + wordsHeight
        stage.wordsEnd = stage.start + (lines.last?.maxX ?? 0)
        stage.hasSnow = moment?.scenery(format)?.falling == .snow
        // Until its height is known, that of a warning with two lines.
        stage.warnings = moment?.hasWarnings == true ? warningsHeight ?? 67 : nil
        return stage
    }

    private func notes(_ moment: Moment) -> [String] {
        let today = LocalDay(moment.now, timeZone: moment.timeZone)
        let arc = SunArc(
            day: today.interval, place: moment.forecast.place, daylight: moment.today.flatMap { Daylight($0.sun) })
        let sun = arc.kind == .staysDown
            ? String(localized: "The sun does not rise.", comment: "A sentence about today, during the polar night.")
            : nil
        return [sun, moment.localTimeNote.map { String(localized: $0) + "." }].compactMap(\.self)
    }

    private func spoken(_ moment: Moment) -> Text {
        Text(verbatim: moment.headline.map { format.spokenTemperature($0.temperature) } ?? "")
    }

    /// Nobody sees the sky then.
    private var isCovered: Bool {
        window.isShowingSettings || window.isShowingRoad || window.attention == .hidden
    }

    /// What the sky is composed for. The page moves aside for the list, and the sky does not.
    private func room(_ stage: WideStage, _ words: [CGRect], _ number: WideNumber, hasRange: Bool) -> WideSkyRoom {
        var rest = stage
        rest.isPushed = false
        var figure = CGRect(
            x: number.origin.x, y: number.origin.y, width: number.figure.width, height: number.figure.height)
        if hasRange {
            figure = figure.union(CGRect(origin: number.range, size: number.isRangeSmall ? ranges.small : ranges.large))
        }
        let tools = stage.capsuleWidth(stage.hasPlacesOpen ? 1 : 3)
        return WideSkyRoom(
            size: stage.size, rim: WideLight(stage, isMirrored: false).depth, number: inWindow(figure, rest),
            words: inWindow(
                CGRect(x: stage.start, y: stage.wordsTop, width: stage.wordsWidth, height: wordsHeight), rest),
            tools: inWindow(CGRect(
                x: stage.page - stage.capsuleMargin - tools, y: stage.capsuleTop, width: tools,
                height: stage.capsuleHeight), rest),
            isMirrored: layoutDirection == .rightToLeft, scale: displayScale)
    }

    /// Something of the page, where it lies on the screen.
    private func inWindow(_ place: CGRect, _ stage: WideStage) -> CGRect {
        let place = place.offsetBy(dx: stage.origin + stage.push, dy: 0)
        return layoutDirection == .rightToLeft ? place.mirrored(in: stage.size.width) : place
    }

    /// Where words stand in the window.
    private func quiet(
        _ cover: WideCover?, _ moment: Moment?, _ stage: WideStage, _ words: [CGRect], _ number: WideNumber
    ) -> [CGRect] {
        let tools = stage.capsuleWidth(stage.hasPlacesOpen || cover != nil ? 1 : 3)
        // The chart and the map have one line there, the chart of a far place a second one.
        let height: CGFloat = cover == .chart && moment?.localTimeNote != nil ? 58 : 36
        var places = cover == nil ? words : [CGRect(x: stage.start, y: stage.wordsTop, width: 320, height: height)]
        places.append(CGRect(
            x: stage.page - stage.capsuleMargin - tools, y: stage.capsuleTop, width: tools,
            height: stage.capsuleHeight))
        if cover == nil, moment?.range != nil, !stage.isPushed {
            places.append(CGRect(origin: number.range, size: number.isRangeSmall ? ranges.small : ranges.large))
        }
        places = places.map { $0.offsetBy(dx: stage.origin + stage.push, dy: 0) }
        places += window.listWords?.places ?? []
        // The system's own signs.
        let signs: CGFloat = stage.isMac ? 40 : 28
        places.append(CGRect(x: 0, y: 0, width: stage.isMac ? 90 : 180, height: signs))
        if !stage.isMac { places.append(CGRect(x: stage.size.width - 90, y: 0, width: 90, height: signs)) }
        guard layoutDirection == .rightToLeft else { return places }
        return places.map { $0.mirrored(in: stage.size.width) }
    }

    /// Escape closes what stands in the place of the page, then the day, then the list.
    private func escape(_ stage: WideStage, _ cover: WideCover?, hasWeather: Bool) -> some View {
        let cover = cover.flatMap { window.canClose($0) ? $0 : nil }
        return Button {
            // Asked now: after the window got another width the key can still have the button from before, when the
            // list was pushed in and no map was open.
            if let cover = window.wideCover(hasWeather: hasWeather), window.canClose(cover) {
                window.close(cover)
            } else if openDay != nil {
                withAnimation(reduceMotion ? nil : .dayOpens) { openDay = nil }
            } else if !window.hasPlacesOpen {
                window.closePlaces()
            }
        } label: {
            Text(verbatim: "")
        }
        .keyboardShortcut(.cancelAction)
        .disabled(
            window.isListBusy || window.isShowingRoad || cover == nil && openDay == nil && !stage.isPushed)
        .opacity(0)
        .accessibilityHidden(true)
    }
}

extension Animation {
    /// The list comes in and the page moves aside.
    static let placesSlide = Animation.timingCurve(0.25, 0.85, 0.3, 1, duration: 0.38)
}

/// The buttons at the upper end of the page. With the places open those have the others.
private struct WideTools: View {
    let window: WindowState
    /// Stands in the place of the page, and can only be closed.
    let cover: WideCover?
    let hasPlaces: Bool
    /// Pale without hours, as on a phone, and gone only at the first start.
    let hasChart: Bool
    let stage: WideStage
    let palette: Palette

    var body: some View {
        let items = items
        if !items.isEmpty {
            FloatingCapsule(items: items, palette: palette, size: size(items.count))
                // Or VoiceOver would keep the frame of a single button, as wide as the capsule, once there are three.
                .id(items.count)
                .frame(width: stage.capsuleWidth(items.count), height: stage.capsuleHeight)
                .offset(
                    x: stage.page - stage.capsuleMargin - stage.capsuleWidth(items.count), y: stage.capsuleTop)
        }
    }

    private func size(_ count: Int) -> FloatingCapsule.Size {
        let button = count == 1 ? CGSize(width: 44, height: 44) : stage.buttonSize
        return FloatingCapsule.Size(
            button: button, sides: (stage.capsuleHeight - button.height) / 2, ends: count == 1 ? 0 : 6,
            symbol: stage.isMac ? 15.5 : 17)
    }

    private var items: [FloatingCapsule.Item] {
        if let cover {
            return [FloatingCapsule.Item(title: Text("Close"), symbol: "xmark") { window.close(cover) }]
        }
        let places = FloatingCapsule.Item(title: Text("Places"), symbol: "list.bullet") { window.openPlaces() }
        let chart = FloatingCapsule.Item(
            title: Text("Chart"), symbol: "chart.xyaxis.line", isEnabled: hasChart
        ) { window.page = .chart }
        let find = FloatingCapsule.Item(title: Text("Find a town"), symbol: "magnifyingglass") {
            window.isFinding = true
        }
        return (stage.hasPlacesOpen ? [] : [places]) + (hasPlaces ? [chart] : []) + (stage.hasPlacesOpen ? [] : [find])
    }
}
