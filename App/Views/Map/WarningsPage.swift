import SwiftUI
import WeatherFrogKit

/// All official warnings in full on an orange sheet that rises over a phone's page.
struct WarningsOverPage: ViewModifier {
    let moment: Moment?
    /// They have run out, and new ones may be on their way.
    let isRenewing: Bool
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds

    /// The sheet keeps its height meanwhile.
    @State private var count = 1

    func body(content: Content) -> some View {
        let warnings = (moment?.forecast.warnings?.value.warnings ?? []).bySeverity
        let isOver = warnings.isEmpty && !isRenewing
        content
            .raisedSheet(
                isPresented: window.isShowingWarnings && !isOver,
                rim: WarningsRim.rim(
                    count: warnings.isEmpty ? count : warnings.count, page: window.pageFrog?.stand.rim),
                look: PhoneLook(palette: look.palette.onWarning, mood: look.mood), window: window, sounds: sounds,
                close: close
            ) {
                WarningsPage(
                    warnings: warnings, credit: moment?.credit ?? .none, palette: look.palette.onWarning, close: close)
            }
            // Once they have run out, new ones do not open the sheet by themselves.
            .onChange(of: isOver) { if isOver { close() } }
            .onChange(of: warnings.count, initial: true) { if !warnings.isEmpty { count = warnings.count } }
            #if DEBUG
            // `-showWarnings YES` for pictures, once there are some.
            .onChange(of: warnings.isEmpty, initial: true) {
                if !warnings.isEmpty, UserDefaults.standard.bool(forKey: "showWarnings") {
                    window.isShowingWarnings = true
                }
            }
            #endif
    }

    private func close() { window.isShowingWarnings = false }
}

extension Palette {
    /// Dark words on orange, by day and by night.
    var onWarning: Palette {
        var palette = self
        palette.paper = WarningColor.paper
        palette.lit = WarningColor.paper
        palette.ink = WarningColor.ink
        palette.ink2 = WarningColor.ink
        palette.blue = WarningColor.ink
        if outline != nil { palette.outline = WarningColor.ink }
        return palette
    }
}

/// Every warning with all its words, each on a sheet of its own.
struct WarningsPage: View {
    let warnings: [OfficialWarning]
    /// The places each is given for, where there is more than one that it could be.
    var places: [OfficialWarning: String] = [:]
    let credit: CreditModel.Credit
    let palette: Palette
    let close: () -> Void

    @AccessibilityFocusState private var spoken: Int?

    var body: some View {
        RaisedPage(title: nil, palette: day, showsWeather: true, close: close) {
            if warnings.isEmpty {
                Text("Loading the weather…")
                    .foregroundStyle(Color(WarningColor.ink))
                    // Beside the button that closes the page.
                    .padding(.trailing, 56)
                    .padding(.horizontal, Stage.margin)
                    .padding(.top, 38)
            }
            VStack(alignment: .leading, spacing: 20) {
                ForEach(Array(warnings.enumerated()), id: \.element.id) { index, warning in
                    FullWarning(warning: warning, places: places[warning], index: index, spoken: $spoken)
                        .padding(.horizontal, Stage.margin)
                        .padding(.top, index == 0 ? 38 : 26)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(alignment: .top) {
                            if index > 0 {
                                // On under all that follow.
                                WarningSheet(outline: palette.outline, isDark: palette.isDark)
                                    .padding(.bottom, -60)
                            }
                        }
                }
            }
            WeatherCreditView(credit: credit, palette: day)
                .padding(.horizontal, Stage.margin)
                .padding(.top, 18)
        }
        // White at 40 %, but not to be seen through: its shadow lies under it.
        .environment(\.roundButtonGround, Color(LinearColor(hex: 0xffc979)))
        // For Apple's mark, whose light one could not be seen on orange.
        .environment(\.colorScheme, .light)
        .task {
            // VoiceOver finds it only once the sheet stands still.
            try? await Task.sleep(for: .milliseconds(600))
            spoken = 0
        }
    }

    /// The round button is light on orange in the dark, too.
    private var day: Palette {
        var day = palette
        day.isDark = false
        return day
    }
}

private struct FullWarning: View {
    let warning: OfficialWarning
    let places: String?
    let index: Int
    let spoken: AccessibilityFocusState<Int?>.Binding

    @ScaledMetric(relativeTo: .title) private var sign = 18
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 3.7) {
            title
                .padding(.top, 1.2)
                .padding(.bottom, 6.8)
                // Beside the button that closes the page. In large text only the sign is there.
                .padding(.trailing, typeSize.isAccessibilitySize ? 0 : 56)
                .wholeLines()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Official warning") + Text(verbatim: ", \(warning.summary)"))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused(spoken, equals: index)
            if let region = warning.region { Text(verbatim: region).wholeLines() }
            if let places {
                Text(
                    "Given for: \(places)",
                    comment: "Under an official warning. The value is a list of towns on a road.")
                    .wholeLines()
            }
            Text(verbatim: warning.severityText).wholeLines()
            Text(verbatim: warning.agency).wholeLines()
            WarningLink(warning: warning, hasArrow: true)
                .fontWeight(.semibold)
                .padding(.top, -0.8)
        }
        .font(.body)
        .tracking(-0.25)
        .lineSpacing(1.7)
        .foregroundStyle(Color(WarningColor.ink))
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The words go on under the sign, or begin there at the largest sizes.
    private var title: some View {
        let symbol = Text(Image(systemName: "exclamationmark.triangle.fill")).font(.system(size: sign, weight: .bold)).baselineOffset(2.3)
        let summary = Text(verbatim: warning.summary)
        return (symbol + Text(verbatim: typeSize.isAccessibilitySize ? "\n" : "\u{2002}") + summary)
            .font(.title.bold())
            .tracking(-0.7)
            .lineSpacing(0.6)
    }
}
