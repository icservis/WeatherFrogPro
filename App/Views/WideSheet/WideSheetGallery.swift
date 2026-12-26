import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the inside of the sheet of a wide window instead of this view when the app is started with
    /// `-showWideSheet YES -wideSize 1194x834`.
    ///
    /// Needs `-sampleMood`. Further arguments: `-wideMac YES`, `-widePlaces YES` with the places open,
    /// `-wideBar 84`, `-wideFold 475.5`, `-wideWords 118` where the words on the sky end, `-wideQuiet YES`,
    /// and those of `todaySectionsHook` about the weather, as `-sampleWarnings 2` and `-openDay 2`.
    /// Only builds with sample weather have it.
    @ViewBuilder func wideSheetGalleryHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showWideSheet") {
            WideSheetGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if SAMPLE_WEATHER
private struct WideSheetGallery: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weatherFormat) private var format
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var openDay: Date?
    @State private var warnings: CGFloat?
    @State private var position = ScrollPosition(edge: .top)

    private let sample = SectionsSample()

    init() { _openDay = State(initialValue: sample?.opened) }

    var body: some View {
        if let sample, let headline = sample.forecast.headline(at: sample.now) {
            let palette = Palette(
                Backdrop(
                    condition: headline.condition, temperature: headline.temperature, isDaylight: headline.isDaylight),
                isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
            GeometryReader { space in
                let stage = stage(space.size)
                ZStack(alignment: .topLeading) {
                    Color(palette.sky.first?.color ?? palette.paper).ignoresSafeArea()
                    sheet(sample, stage, palette)
                        .frame(width: stage.sheetWidth, height: stage.height - stage.rim)
                        .background(alignment: .top) {
                            SheetPaper(
                                size: CGSize(width: stage.sheetWidth, height: stage.height), palette: palette) {}
                        }
                        .clipShape(UnevenRoundedRectangle(
                            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
                        .offset(x: stage.origin, y: stage.rim)
                }
            }
            .ignoresSafeArea()
            #if os(macOS)
            // Takes the picture when started with `-snapshot YES`.
            .modifier(AttentionObserver { _, _ in })
            #endif
        }
    }

    private func sheet(_ sample: SectionsSample, _ stage: WideStage, _ palette: Palette) -> some View {
        ScrollView {
            WideSheet(
                moment: sample.moment, stage: stage, palette: palette, format: format, openDay: $openDay,
                isQuiet: UserDefaults.standard.bool(forKey: "wideQuiet"))
        }
        .scrollPosition($position)
        .followsSheet($position, place: nil, window: stage.size)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .scrollClipDisabled()
        .plainScrollEdge()
        .onPreferenceChange(WideWarningsHeight.self) { height in
            Task { @MainActor in warnings = height }
        }
        .padding(.bottom, stage.markHeight)
    }

    private func stage(_ window: CGSize) -> WideStage {
        let arguments = UserDefaults.standard
        let asked = arguments.string(forKey: "wideSize")?.split(separator: "x").compactMap { Double($0) } ?? []
        let size = asked.count == 2 ? CGSize(width: asked[0], height: asked[1]) : window
        let fold = arguments.double(forKey: "wideFold")
        let words = arguments.double(forKey: "wideWords")
        return WideStage(
            size: size, hasPlacesOpen: arguments.bool(forKey: "widePlaces"), isMac: arguments.bool(forKey: "wideMac"),
            bar: arguments.double(forKey: "wideBar"), warnings: warnings, wordsFoot: words,
            hasLargeText: typeSize.isAccessibilitySize, fold: fold > 0 ? fold : nil)
    }
}
#endif
