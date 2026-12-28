import SwiftUI
import WeatherFrogKit

/// The sheet with what scrolls in it, the row with the mark under that, and the shadow of the frog.
struct WideSheetFrame: View {
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    let sounds: FrogSounds
    let moment: Moment?
    /// `nil` with weather.
    let scene: PageScene?
    let hasPlaces: Bool
    let stage: WideStage
    let palette: Palette
    let format: WeatherFormat
    let isFrogAwake: Bool
    let frogX: CGFloat
    @Binding var openDay: Date?
    @Binding var warningsHeight: CGFloat?

    @State private var contentHeight: CGFloat = 0
    /// Nothing has to scroll while no day is open. Opening one does not move the mark.
    @State private var fits = true
    @State private var markWidth: CGFloat = 190
    #if SAMPLE_WEATHER
    @State private var labelWidth: CGFloat = 190
    #endif
    @State private var position = ScrollPosition(edge: .top)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // On past the foot of the window, where its outline would show, and the sky while the rim is on its way down
        // from a warning that is gone.
        let depth = stage.height - stage.rim + 60 + stage.height * 0.1
        ZStack(alignment: .topLeading) {
            SheetPaper(size: CGSize(width: stage.sheetWidth, height: depth), palette: palette) {}
                .recolors()
                .allowsHitTesting(false)
            scroll.accessibilitySortPriority(5)
            if let moment {
                WideFoot(
                    moment: moment, stage: stage, palette: palette, fits: fits, isDayOpen: openDay != nil,
                    markWidth: $markWidth)
                    .stands(y: stage.markTop - stage.rim, isStill: reduceMotion)
                    .transition(.numbers)
            }
            EdgeFrogShadow(isAwake: isFrogAwake, size: stage.frogSize, palette: palette)
                .stands(
                    x: frogX + 9 * stage.frogWidth / 320, y: stage.frogTop - stage.rim + 10 * stage.frogWidth / 320,
                    isStill: reduceMotion)
                .allowsHitTesting(false)
        }
        .frame(width: stage.sheetWidth, height: depth, alignment: .topLeading)
        .clipShape(.rect(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
        .onPreferenceChange(WideSheetFits.self) { new in
            Task { @MainActor in if let new, fits != new { fits = new } }
        }
        .onPreferenceChange(WideWarningsHeight.self) { height in
            Task { @MainActor in if warningsHeight != height { warningsHeight = height } }
        }
        .overlay(alignment: .top) {
            ZStack {
                if moment?.scenery(format)?.falling == .snow {
                    LyingSnow(isWide: true).frame(width: stage.sheetWidth).offset(y: -LyingSnow.edge)
                }
            }
            .recolors()
        }
        #if SAMPLE_WEATHER
        .overlay(alignment: .topLeading) { label }
        #endif
    }

    private var scroll: some View {
        ScrollView {
            VStack(spacing: 0) {
                if window.isRefreshing {
                    ProgressView { Text("Loading the weather…") }
                        .labelsHidden()
                        .controlSize(.small)
                        .tint(Color(palette.ink2))
                        .frame(width: stage.page, height: Self.spinnerRoom + 26, alignment: .center)
                        .padding(.bottom, -26)
                        .frame(width: stage.sheetWidth, alignment: .leading)
                }
                content
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                // It goes on behind the row with the mark: days that fit reach down beside the mark, and are pressed
                // there.
                Color.clear.frame(height: stage.clear + stage.markHeight - sight).accessibilityHidden(true)
            }
            .mask(alignment: .top) { SoftTop(height: stage.clear + stage.markHeight) }
            .mask(alignment: .top) {
                SoftFoot(height: sight, content: runsOut ? length : nil, row: stage.markHeight)
            }
        }
        .scrollPosition($position)
        .followsSheet($position, place: weather.place?.id, window: stage.size)
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .rimWindow()
        .refreshable {
            sounds.play(.drip)
            await weather.refresh()
        }
        .frame(width: stage.sheetWidth, height: stage.clear + stage.markHeight)
        .mask(alignment: .topLeading) {
            SoftSide(end: stage.isPushed ? stage.sight : nil)
                .frame(height: runsOut ? sight : nil)
        }
    }

    @ViewBuilder private var content: some View {
        if let moment {
            WideSheet(
                moment: moment, stage: stage, palette: palette, format: format, openDay: $openDay,
                isQuiet: stage.isPushed, hands: frogX...(frogX + stage.frogWidth))
                // Another place begins with its first hour.
                .id(weather.place?.id)
                .transition(.numbers)
        } else if let scene {
            NoWeatherRows(
                scene: scene, weather: weather, window: window, search: search, palette: palette,
                hasWays: stage.hasWaysOnPage, hasField: !stage.hasPlacesOpen, top: stage.rowsTop,
                foot: stage.isLow ? 16 : 34)
                .frame(width: rowsWidth)
                .padding(.leading, stage.start)
                .frame(width: stage.sheetWidth, alignment: .leading)
                .transition(.opacity)
        }
    }

    /// Of a page without weather. Beside the list of a phone on its side it ends before the page runs out.
    private var rowsWidth: CGFloat {
        guard stage.isLow else { return min(420, stage.page - stage.start - stage.margin) }
        return min(360, (stage.isPushed ? stage.sight - SoftSide.width : stage.page - stage.margin) - stage.start)
    }

    /// How far the sheet moves down while the weather is asked for again.
    private static let spinnerRoom: CGFloat = 48

    /// All that scrolls.
    private var length: CGFloat { contentHeight + (window.isRefreshing ? Self.spinnerRoom : 0) }

    /// The room over the row with the mark. A low page without weather needs that of the row, too, which is empty then.
    private var sight: CGFloat { stage.clear + (stage.isLow && moment == nil ? stage.markHeight : 0) }

    /// It is longer than that.
    private var runsOut: Bool { length > sight + 1 }

    #if SAMPLE_WEATHER
    @ViewBuilder private var label: some View {
        if let stand = SampleStand(
            on: stage, label: labelWidth, mark: moment == nil ? nil : markWidth, hasPlaces: hasPlaces) {
            SampleLabel(font: .wide(.footnote))
                .fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { labelWidth = $0 }
                .accessibilitySortPriority(10)
                .offset(x: stand.x, y: stand.y - stage.rim)
        }
    }
    #endif
}

/// What has scrolled up runs out under the frog's edge.
private struct SoftTop: View {
    let height: CGFloat

    @Environment(\.rimDrop) private var drop

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: SoftEnd.height)
            Color.black
        }
        // Longer, for while it is pulled down.
        .frame(height: height + 400)
        .visualEffect { [drop] layer, proxy in
            let scrolled = SoftEnd.scrolled(proxy) - drop
            return layer.offset(y: scrolled - SoftEnd.height * (1 - min(1, max(0, scrolled) / SoftEnd.height)))
        }
    }
}

/// What goes on runs out over the row with the mark.
private struct SoftFoot: View {
    let height: CGFloat
    /// `nil` when all of it fits, and reaches down into the row.
    let content: CGFloat?
    let row: CGFloat

    @Environment(\.rimDrop) private var drop

    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: SoftEnd.height)
        }
        .frame(height: height + 400)
        .visualEffect { [height, content, row, drop] layer, proxy in
            let scrolled = SoftEnd.scrolled(proxy) - drop
            guard let content else { return layer.offset(y: scrolled - 400 + SoftEnd.height + row) }
            let under = max(0, content - height - scrolled)
            return layer.offset(y: scrolled - 400 + SoftEnd.height * (1 - min(1, under / SoftEnd.height)))
        }
    }
}

private enum SoftEnd {
    static let height: CGFloat = 26

    /// Points the sheet is scrolled, for a view that lies at its beginning.
    static func scrolled(_ proxy: GeometryProxy) -> CGFloat {
        -proxy.frame(in: .scrollView(axis: .vertical)).minY
    }
}

/// The page runs out before the window's end when the list has moved it aside.
private struct SoftSide: View {
    static let width: CGFloat = 40
    let end: CGFloat?

    var body: some View {
        if let end {
            HStack(spacing: 0) {
                Color.black.frame(width: max(0, end - Self.width))
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: Self.width)
            }
        } else {
            Color.black
        }
    }
}
