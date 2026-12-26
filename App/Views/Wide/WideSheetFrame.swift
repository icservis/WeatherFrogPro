import SwiftUI
import WeatherFrogKit

/// The sheet with what scrolls in it, the row with the mark under that, and the shadow of the frog.
struct WideSheetFrame: View {
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    let sounds: FrogSounds
    let moment: Moment?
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
    @State private var position = ScrollPosition(edge: .top)

    var body: some View {
        ZStack(alignment: .topLeading) {
            // On past the foot of the window, where its outline would show.
            SheetPaper(
                size: CGSize(width: stage.sheetWidth, height: stage.height - stage.rim + 60), palette: palette) {}
                .allowsHitTesting(false)
            scroll.accessibilitySortPriority(5)
            if let moment {
                WideFoot(
                    moment: moment, stage: stage, palette: palette, fits: fits, isDayOpen: openDay != nil,
                    markWidth: $markWidth)
                    .offset(y: stage.markTop - stage.rim)
            }
            EdgeFrogShadow(isAwake: isFrogAwake, size: stage.frogSize, palette: palette)
                .offset(
                    x: frogX + 9 * stage.frogWidth / 320, y: stage.frogTop - stage.rim + 10 * stage.frogWidth / 320)
                .allowsHitTesting(false)
        }
        .frame(width: stage.sheetWidth, height: stage.height - stage.rim, alignment: .topLeading)
        .clipShape(.rect(
            topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
        .onPreferenceChange(WideSheetFits.self) { new in
            Task { @MainActor in if let new, fits != new { fits = new } }
        }
        .onPreferenceChange(WideWarningsHeight.self) { height in
            Task { @MainActor in if warningsHeight != height { warningsHeight = height } }
        }
        .overlay(alignment: .top) {
            if moment?.scenery?.falling == .snow {
                LyingSnow(isWide: true).frame(width: stage.sheetWidth).offset(y: -LyingSnow.edge)
            }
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
                // It goes on behind the row with the mark: days that fit reach down beside the mark, and are pressed there.
                Color.clear.frame(height: stage.markHeight).accessibilityHidden(true)
            }
            .mask(alignment: .top) { SoftTop(height: stage.inside + stage.markHeight) }
            .mask(alignment: .top) {
                SoftFoot(height: stage.inside, content: runsOut ? length : nil, row: stage.markHeight)
            }
        }
        .scrollPosition($position)
        .followsSheet($position, place: weather.place?.id, window: stage.size)
        .scrollIndicators(.hidden)
        .plainScrollEdge()
        .refreshable {
            sounds.play(.drip)
            await weather.refresh()
        }
        .frame(width: stage.sheetWidth, height: stage.inside + stage.markHeight)
        .mask(alignment: .topLeading) {
            SoftSide(end: stage.isPushed ? stage.sight : nil)
                .frame(height: runsOut ? stage.inside : nil)
        }
    }

    @ViewBuilder private var content: some View {
        if let moment {
            WideSheet(
                moment: moment, stage: stage, palette: palette, format: format, openDay: $openDay,
                isQuiet: stage.isPushed, hands: frogX...(frogX + stage.frogWidth))
                // Another place begins with its first hour.
                .id(weather.place?.id)
        } else {
            NoWeatherRows(weather: weather, window: window, search: search, palette: palette)
                .frame(width: min(420, stage.page - 2 * stage.margin))
                .padding(.leading, stage.margin)
                .frame(width: stage.sheetWidth, alignment: .leading)
        }
    }

    /// How far the sheet moves down while the weather is asked for again.
    private static let spinnerRoom: CGFloat = 48

    /// All that scrolls.
    private var length: CGFloat { contentHeight + (window.isRefreshing ? Self.spinnerRoom : 0) }

    /// It is longer than the room over the row with the mark.
    private var runsOut: Bool { length > stage.inside + 1 }

    #if SAMPLE_WEATHER
    /// On the edge of the sheet. Beside the list the frog's hands need that place, so it stands behind the mark, or
    /// where that has no room not at all, because the list has one too.
    @ViewBuilder private var label: some View {
        if !stage.isPushed {
            SampleLabel(font: .wide(.footnote))
                .accessibilitySortPriority(10)
                .offset(x: stage.margin - 4, y: -6)
        } else if stage.margin + markWidth + 24 + 200 <= stage.sight {
            SampleLabel(font: .wide(.footnote))
                .fixedSize()
                .offset(x: stage.margin + markWidth + 24, y: stage.markTop - stage.rim + 8)
        }
    }
    #endif
}

/// What has scrolled up runs out under the frog's edge.
private struct SoftTop: View {
    let height: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: SoftEnd.height)
            Color.black
        }
        // Longer, for while it is pulled down.
        .frame(height: height + 400)
        .visualEffect { layer, proxy in
            let scrolled = SoftEnd.scrolled(proxy)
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

    var body: some View {
        VStack(spacing: 0) {
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: SoftEnd.height)
        }
        .frame(height: height + 400)
        .visualEffect { [height, content, row] layer, proxy in
            let scrolled = SoftEnd.scrolled(proxy)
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
    let end: CGFloat?

    var body: some View {
        if let end {
            HStack(spacing: 0) {
                Color.black.frame(width: max(0, end - 40))
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: 40)
            }
        } else {
            Color.black
        }
    }
}
