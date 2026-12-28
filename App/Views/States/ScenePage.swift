import SwiftUI
import WeatherFrogKit

/// A page without weather: a sentence on the sky, a sign in the place of the number, and a sheet with what can
/// be done, held by the frog. It begins where the page before it stood.
struct ScenePage<Rows: View>: View {
    let kind: SceneLayout.Kind
    let words: SceneWords
    let sign: SceneSign?
    let sky: PageSky
    let mood: FrogMood
    let place: Place.ID?
    let window: WindowState
    let sounds: FrogSounds
    /// The page before is held for as long as this one has nothing to say yet.
    let isWaiting: Bool
    /// The room at the end of the sheet that the buttons over it take.
    let foot: CGFloat
    @ViewBuilder let rows: Rows

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            SceneScreen(
                page: self, arrival: Arrival(in: window, place: place, name: words.name),
                size: CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom),
                safeTop: insets.top, sides: PageSides(insets))
                .ignoresSafeArea()
        }
        .modifier(SkyToTheTop())
        .onChange(of: words.sentence, initial: true) { window.pageTells(words.sentence) }
    }
}

private struct SceneScreen<Rows: View>: View {
    let page: ScenePage<Rows>
    let size: CGSize
    let safeTop: CGFloat
    let sides: PageSides

    /// Only what was there when the page came.
    @State private var arrival: Arrival?
    @State private var hasArrived = false
    /// Its own colours may come before it moves.
    @State private var hasOwnLook = false
    @State private var header: CGFloat
    @State private var rows: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction

    init(page: ScenePage<Rows>, arrival: Arrival?, size: CGSize, safeTop: CGFloat, sides: PageSides) {
        self.page = page
        self.size = size
        self.safeTop = safeTop
        self.sides = sides
        _arrival = State(initialValue: arrival)
        _header = State(initialValue: 70)
    }

    /// Stands as the page before did.
    private var isHeld: Bool { arrival != nil && !hasArrived }
    /// In the colours of that page.
    private var isLookHeld: Bool { isHeld && !hasOwnLook }

    var body: some View {
        let own = page.sky.palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let layout = SceneLayout(
            page.kind, sign: page.sign, size: size, safeTop: safeTop, sides: sides, header: header,
            rows: rows, hasLargeText: typeSize.isAccessibilitySize)
        let stage = arrival.map {
            isHeld && !reduceMotion ? $0.begin(layout.stage, isMirrored: direction == .rightToLeft) : layout.stage
        } ?? layout.stage
        ScrollView {
            page.rows
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rows = $0 }
                .opacity(isHeld ? 0 : 1)
                .foregroundStyle(Color(own.ink))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Stage.margin)
                .padding(.top, SceneLayout.rowsTop)
                .padding(.bottom, page.foot)
                .mask(alignment: .top) { RowFade(stage: stage) }
                // In one piece, as on Today.
                .geometryGroup()
                .padding(.top, stage.rim)
                .frame(width: size.width, alignment: .top)
                .frame(minHeight: size.height, alignment: .top)
                .background(alignment: .topLeading) { layers(layout, stage, own) }
                .overlay(alignment: .topLeading) {
                    TodayFrog(
                        mood: page.mood, window: page.window, sounds: page.sounds, hasWarnings: false,
                        isResting: page.window.isSceneCovered, stage: stage, palette: own)
                }
                .rimPage()
        }
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .scrollClipDisabled(!sides.isEmpty)
        .rimWindow()
        .frame(width: size.width, height: size.height)
        .padding(sides.inward)
        .background(Color(own.paper))
        .clipped()
        .clockScheme(arrival == nil ? own.clock : held.clock)
        .departs(page.window, as: departure(layout), under: isLookHeld ? arrival?.from.sky ?? page.sky : page.sky)
        .task(id: page.isWaiting) {
            // A town that was picked on a raised sheet. Once that has gone, the sky of the place before would stand
            // under the new name, and until then the sheet hides how it goes.
            let isBehindSheet = page.window.isFrogOnSheet
            guard !hasArrived, !page.isWaiting || isBehindSheet else { return }
            await Arrival.isLaidOut()
            guard !Task.isCancelled else { return }
            if page.isWaiting { return withAnimation(.departs) { hasOwnLook = true } }
            withAnimation(.arrives) { hasArrived = true } completion: { arrival = nil }
        }
    }

    private func layers(_ layout: SceneLayout, _ stage: Stage, _ own: Palette) -> some View {
        let motion = Motion(stage: stage)
        return ZStack(alignment: .topLeading) {
            StageSky(fields: own.sky, stage: stage)
            if let arrival {
                DepartingSky(arrival: arrival, isHeld: isLookHeld, stage: stage)
                    .departing(!isLookHeld)
            }
            SceneHeader(words: page.words, stage: stage, palette: own)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { header = $0 }
                .opacity(isLookHeld ? 0 : 1)
            if let sign = layout.sign {
                SceneSignView(stand: sign, stage: stage, palette: own, isResting: page.window.isSceneCovered)
                    // Not before the sheet has arrived, which would push it through the sentence.
                    .animation(.easeInOut(duration: 0.25)) { $0.opacity(arrival == nil ? 1 : 0) }
                    .id(sign.sign)
                    .transition(.tellsNext)
            }
            SheetView(stage: stage, palette: sheet(own), isFrogAwake: page.mood != .asleep)
                .follows { motion.sheet($0) }
            if let arrival {
                DepartingSheet(arrival: arrival, stage: stage)
                    .departing(!isLookHeld)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: page.sign)
        .animation(.easeInOut(duration: 0.25), value: page.words)
        .animation(.departs, value: page.sky)
    }

    private var held: Palette {
        (arrival?.from.sky ?? page.sky)
            .palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
    }

    /// While the page before is held, that one is what is on the screen.
    private func departure(_ layout: SceneLayout) -> Departure? {
        // Only passing, in the colours of what was seen last: the weather is there in no time.
        if page.isWaiting, arrival == nil, page.sky != .off { return nil }
        if isLookHeld, let arrival { return arrival.from }
        return Departure(sky: page.sky, words: page.words, sign: layout.sign, place: page.place)
    }

    private func sheet(_ palette: Palette) -> Palette {
        var palette = palette
        if page.window.isFrogOnSheet { palette.castOpacity = 0 }
        return palette
    }
}
