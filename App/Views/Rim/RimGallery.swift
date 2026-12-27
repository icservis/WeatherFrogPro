import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the first screen of every backdrop instead of this view when the app is started with
    /// `-showRimGallery YES`. Swipe from one to the next.
    ///
    /// Further arguments: `-rimGalleryPage sun|heat|rain|night|frost|cloud`, `-rimScroll 200` to stand
    /// part way up, `-rimText "104°"` for another number (`-` for none), `-rimAsleep YES`.
    /// Only builds with sample weather have a gallery.
    @ViewBuilder func rimGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showRimGallery") {
            RimGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if SAMPLE_WEATHER

private struct RimGallery: View {
    private let scroll: CGFloat
    private let text: String?
    private let isFrogAwake: Bool
    @State private var page: Backdrop?

    init() {
        let defaults = UserDefaults.standard
        let name = defaults.string(forKey: "rimGalleryPage")
        scroll = defaults.double(forKey: "rimScroll")
        text = defaults.string(forKey: "rimText")
        isFrogAwake = !defaults.bool(forKey: "rimAsleep")
        _page = State(initialValue: Backdrop.allCases.first { "\($0)" == name } ?? .sun)
    }

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            let size = CGSize(width: space.size.width, height: space.size.height + insets.top + insets.bottom)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(Backdrop.allCases, id: \.self) { backdrop in
                        RimGalleryPage(
                            sample: RimSample(backdrop), size: size, safeTop: insets.top, scroll: scroll, text: text,
                            isFrogAwake: isFrogAwake, isCovered: backdrop != page)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .modifier(PlainScrollEdge())
            .ignoresSafeArea()
        }
        #if os(macOS)
        // Takes the picture when started with `-snapshot YES`.
        .modifier(AttentionObserver { _, _ in })
        #endif
    }
}

/// The first screen, put together from the pieces, over an empty sheet.
private struct RimGalleryPage: View {
    let sample: RimSample
    let size: CGSize
    let safeTop: CGFloat
    let scroll: CGFloat
    let text: String?
    let isFrogAwake: Bool
    let isCovered: Bool

    @State private var header: CGFloat = 82
    @State private var title = CGSize(width: 0, height: 26)
    @State private var range = CGSize(width: 62, height: 56)
    @State private var position = ScrollPosition(edge: .top)
    @State private var cache = TemperatureFigureCache()
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.weatherFormat) private var format

    var body: some View {
        let palette = Palette(
            sample.backdrop, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        let known = text == "-" ? nil : text ?? format.temperature(sample.temperature)
        let page = Stage(
            size: size, safeTop: safeTop, header: header, title: title.height,
            hasLargeText: typeSize.isAccessibilitySize)
        let figures = cache.figures(
            known, height: page.figureRoom, line: page.line, beside: page.hasLargeText ? 0 : 6 + range.width)
        let stage = Stage(
            size: size, safeTop: safeTop, header: header, title: title.height, hasLargeText: page.hasLargeText,
            figure: figures.big.height)
        let motion = Motion(stage: stage)
        ScrollView {
            ZStack(alignment: .topLeading) {
                Color.clear.frame(width: size.width, height: stage.pageHeight)
                sky(stage, palette)
                FallingView(falling: sample.falling, isCovered: isCovered)
                    .frame(width: stage.size.width, height: stage.skyHeight)
                    .follows { _ in Pose() }
                if sample.falling == .rain {
                    Splashes(isCovered: isCovered)
                        .frame(width: stage.size.width)
                        .follows { Pose(y: motion.rim($0) - Splashes.edge) }
                }
                number(known, figures, stage, palette)
                words(stage)
                    .foregroundStyle(Color(palette.words))
                SheetView(stage: stage, palette: palette, isFrogAwake: isFrogAwake)
                    .follows { motion.sheet($0) }
                if stage.hasLargeText {
                    HStack(spacing: 24) { highAndLow }
                        .foregroundStyle(Color(palette.ink))
                        .padding(.horizontal, Stage.margin)
                        .padding(.top, stage.rim + 40)
                }
                if sample.falling == .snow {
                    LyingSnow()
                        .frame(width: stage.size.width)
                        .follows { Pose(y: motion.rim($0) - LyingSnow.edge) }
                }
                EdgeFrog(isAwake: isFrogAwake, size: stage.frogSize)
                    .follows { motion.frog($0) }
            }
            // Layers held against the scrolling must not make the page longer.
            .frame(width: size.width, height: stage.pageHeight, alignment: .topLeading)
            .rimPage()
        }
        .scrollPosition($position)
        // To stand part way up is what `-rimScroll` asks for.
        .scrollTargetBehavior(RimStop(travel: scroll == 0 ? stage.travel : 0))
        .scrollIndicators(.hidden)
        .modifier(PlainScrollEdge())
        .ignoresSafeArea()
        .frame(width: size.width, height: size.height)
        .overlay(alignment: .bottom) {
            FootBar(places: Self.places, chart: Self.chart, find: Self.find, palette: palette)
                .padding(.bottom, FootStand.margin)
        }
        .background(Color(palette.paper))
        .clipped()
        .task {
            guard scroll != 0 else { return }
            // Not before the words are measured.
            try? await Task.sleep(for: .milliseconds(400))
            position.scrollTo(y: scroll)
        }
    }

    private static let places = FloatingCapsule.Item(title: Text(verbatim: "Places"), symbol: "list.bullet") {}
    private static let chart = FloatingCapsule.Item(title: Text(verbatim: "Chart"), symbol: "chart.xyaxis.line") {}
    private static let find = FloatingCapsule.Item(
        title: Text(verbatim: "Find a town"), symbol: "magnifyingglass") {}

    private func sky(_ stage: Stage, _ palette: Palette) -> some View {
        let motion = Motion(stage: stage)
        return SkyView(fields: palette.sky, ratio: stage.skyHeight / stage.rim)
            .frame(width: stage.size.width, height: stage.skyHeight)
            .follows { motion.sky($0) }
    }

    @ViewBuilder private func number(
        _ known: String?, _ figures: TemperatureFigures, _ stage: Stage, _ palette: Palette
    ) -> some View {
        let motion = Motion(stage: stage)
        let tall = figures.big.height
        let small = figures.docked.height
        TemperatureFigureView(figure: figures.big, palette: palette, stage: stage)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: known ?? "No temperature"))
            .accessibilityAddTraits(.isHeader)
            .follows { motion.figure(tall, $0) }
        TemperatureFigureView(figure: figures.docked, palette: palette, stage: stage)
            .accessibilityHidden(true)
            .follows { motion.docked(small, over: tall, $0) }
        // The largest sizes show it on the sheet, here the frog would sit on it.
        if !stage.hasLargeText {
            let ring = figures.big.degree.maxY
            let x = min(figures.big.degree.minX + 2, stage.line - range.width)
            VStack(alignment: .leading, spacing: 0) { highAndLow }
                .foregroundStyle(Color(palette.range))
                .onGeometryChange(for: CGSize.self) { $0.size } action: { range = $0 }
                .follows { [size = range.height] in motion.range(beside: tall, under: ring, x: x, size: size, $0) }
        }
    }

    @ViewBuilder private var highAndLow: some View {
        RimReach(symbol: "arrow.up", name: "High", text: format.temperature(sample.high))
        RimReach(symbol: "arrow.down", name: "Low", text: format.temperature(sample.low))
    }

    private func words(_ stage: Stage) -> some View {
        let motion = Motion(stage: stage)
        let isLong = title.width > stage.nameRoom
        let name = Text(verbatim: sample.place).font(.title2.weight(.semibold)).tracking(-0.44)
        return VStack(alignment: .leading, spacing: 0) {
            name
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { title = $0 }
                .follows(isNested: true) { Pose(opacity: isLong ? motion.fullName($0) : 1) }
                .overlay(alignment: .leading) {
                    if isLong {
                        name
                            .lineLimit(1)
                            .frame(width: stage.nameRoom, alignment: .leading)
                            .fixedSize()
                            .accessibilityHidden(true)
                            .follows(isNested: true) { Pose(opacity: motion.shortName($0)) }
                    }
                }
                .padding(.bottom, 1.7)
            VStack(alignment: .leading, spacing: 5.5) {
                Text(verbatim: sample.condition).font(.title2).tracking(-0.44)
                Text(verbatim: sample.outlook)
                    .font(.body.weight(.medium))
                    .tracking(-0.25)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .follows(isNested: true) { Pose(opacity: motion.words($0)) }
        }
        .frame(width: stage.size.width - 2 * Stage.margin, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { header = $0 }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .follows { motion.header($0) }
    }
}

/// The high or the low of the day.
private struct RimReach: View {
    let symbol: String
    let name: String
    let text: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbol)
                .imageScale(.small)
                .font(typeSize.isAccessibilitySize ? .title3.weight(.semibold) : .system(size: 13, weight: .semibold))
                .frame(minWidth: 15)
                .accessibilityLabel(Text(verbatim: name))
            Text(verbatim: text)
                .font(.title2.weight(.semibold))
                .tracking(-0.44)
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .combine)
    }
}

/// From iOS 26 on a scroll view blurs what comes near the clock. Here that is the header, which never
/// scrolls away.
private struct PlainScrollEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.scrollEdgeEffectHidden(true, for: .all)
        } else {
            content
        }
    }
}

private struct RimSample {
    let backdrop: Backdrop
    var falling = Falling.none
    let place, condition, outlook: String
    let temperature, high, low: Double

    init(_ backdrop: Backdrop) {
        self.backdrop = backdrop
        switch backdrop {
        case .sun:
            (place, condition, outlook) = ("Prague", "Mostly clear", "Dry until Sunday. Warmest at 16:00.")
            (temperature, high, low) = (21, 27, 13)
        case .heat:
            (place, condition, outlook) = ("Seville", "Clear, feels like 41°", "Dry for three days. 27° by midnight.")
            (temperature, high, low) = (39, 40, 23)
        case .rain:
            falling = .rain
            (place, condition, outlook) = (
                "Prague", "Rain, feels like 6°", "Stops at 10:00, back from 12:00 to 19:00.")
            (temperature, high, low) = (9, 11, 6)
        case .night:
            (place, condition, outlook) = ("Prague", "Clear", "Dry until Sunday. Up to 29° tomorrow.")
            (temperature, high, low) = (16, 27, 13)
        case .frost:
            falling = .snow
            (place, condition, outlook) = (
                "Longyearbyen", "Snow, feels like \u{2212}23°", "Stops at 10:00, back at 17:00.")
            (temperature, high, low) = (-14, -11, -17)
        case .cloud:
            (place, condition, outlook) = ("Brno", "Cloudy", "Dry until Sunday.")
            (temperature, high, low) = (12, 14, 8)
        }
    }
}
#endif
