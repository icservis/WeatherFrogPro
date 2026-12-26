import SwiftUI
import WeatherFrogKit

extension EnvironmentValues {
    /// How far the title and the round buttons reach down from a raised sheet's edge, over a page that does not scroll.
    @Entry var sheetHead: CGFloat = 84
}

/// What lies on a raised sheet: its title and round buttons, which stay, and the page that runs out below them.
struct RaisedPage<Rows: View>: View {
    /// Without one the page has its own first line, level with the round button, and starts at the edge.
    let title: Text?
    /// A name is made smaller rather than broken over two lines.
    var isName = false
    let palette: Palette
    /// Leads one step up, when there is one.
    var back: (() -> Void)?
    /// Without it the page lies under the title, as high as the sheet, and scrolls by itself or not at all.
    var scrolls = true
    /// While the page needs the room of its title, such as over the keyboard in large text.
    var hidesTitle = false
    /// Sample builds say on the sheet, too, that its weather is made up.
    var showsWeather = false
    let close: () -> Void
    /// Starts 72 under the edge, or right under a title of two lines. Add 26 over a heading and 20 over plain text.
    @ViewBuilder let rows: Rows

    @State private var titleHeight: CGFloat = 0
    @AccessibilityFocusState private var isTitleSpoken: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.pullRoom) private var room

    var body: some View {
        // The largest title needs the room, so it goes away with the page, from under the buttons.
        let isTitleLoose = typeSize.isAccessibilitySize && scrolls && title != nil
        // What a second line of the title takes. It stands 38 under the edge.
        let extra = isTitleLoose || title == nil ? 0 : max(0, 38 + titleHeight - 72)
        ZStack(alignment: .topLeading) {
            head(hasTitle: !isTitleLoose)
                .zIndex(1)
            if scrolls {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if isTitleLoose { titleText.padding(.horizontal, Stage.margin) }
                        rows.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.top, title == nil ? 0 : isTitleLoose ? 85 : 72 + extra)
                    .padding(.bottom, foot)
                }
                .scrollBounceBehavior(.basedOnSize)
                .plainScrollEdge()
                .mask {
                    RunOut(fade: title == nil ? 0...0 : isTitleLoose ? 14...34 : SheetMotion.fade, extra: extra)
                }
                #if os(iOS)
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top <= 0.5
                } action: { _, isAtTop in
                    room?.depth = isAtTop ? .infinity : PullRoom.head
                }
                #endif
            } else {
                rows
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .environment(\.sheetHead, max(84, 45 + titleHeight))
            }
        }
        #if SAMPLE_WEATHER
        .overlay(alignment: .bottom) {
            if showsWeather { SampleLabel().padding(.bottom, 34) }
        }
        #endif
        .onAppear { if !scrolls { room?.depth = PullRoom.head } }
        .task {
            // VoiceOver finds the title only once the sheet stands still.
            try? await Task.sleep(for: .milliseconds(600))
            isTitleSpoken = true
        }
    }

    private var foot: CGFloat {
        #if SAMPLE_WEATHER
        showsWeather ? 104 : 48
        #else
        48
        #endif
    }

    private func head(hasTitle: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if let back {
                RoundButton(
                    title: Text("Back", comment: "Spoken for the arrow that leads one page back on a sheet."),
                    symbol: "chevron.backward", palette: palette, action: back)
            }
            if hasTitle, title != nil {
                titleText
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { titleHeight = $0 }
                    // The first line is level with the buttons.
                    .padding(.top, 5)
                    .padding(.leading, back == nil ? 4 : 0)
                    .modifier(PaperGlow(paper: scrolls ? nil : palette.paper))
                    .opacity(hidesTitle ? 0 : 1)
                    .animation(.smooth(duration: 0.2), value: hidesTitle)
            }
            Spacer(minLength: 0)
            CloseButton(palette: palette, action: close)
        }
        .padding(.horizontal, 16)
        .padding(.top, 33)
    }

    private var titleText: some View {
        title?
            .font(.title.weight(.semibold))
            .tracking(-0.7)
            .lineLimit(isName ? 1 : nil)
            .minimumScaleFactor(isName ? 0.6 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($isTitleSpoken)
    }
}

/// Lifts a title off what lies under it.
private struct PaperGlow: ViewModifier {
    let paper: LinearColor?

    func body(content: Content) -> some View {
        let paper = paper.map { Color($0) } ?? .clear
        content
            .shadow(color: paper, radius: 7)
            .shadow(color: paper, radius: 7)
            .shadow(color: paper, radius: 2.5)
    }
}

/// Hides what has scrolled up under the title and the buttons.
private struct RunOut: View {
    let fade: ClosedRange<CGFloat>
    let extra: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: fade.lowerBound + extra)
            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                .frame(height: fade.upperBound - fade.lowerBound)
            Color.black
        }
        .ignoresSafeArea()
    }
}
