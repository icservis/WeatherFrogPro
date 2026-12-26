import SwiftUI
import WeatherFrogKit

/// All official warnings in full over a phone's page. For now on a sheet of the system.
struct WarningsOverPage: ViewModifier {
    let moment: Moment?
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds

    func body(content: Content) -> some View {
        let warnings = moment?.forecast.warnings?.value.warnings ?? []
        let isShown = Binding {
            window.isShowingWarnings && !warnings.isEmpty
        } set: {
            window.isShowingWarnings = $0
        }
        content.sheet(isPresented: isShown) {
            WarningPage(warnings: warnings, outline: look.palette.outline)
        }
    }
}

/// Every warning with all its words.
private struct WarningPage: View {
    let warnings: [OfficialWarning]
    let outline: LinearColor?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: -Stage.corner) {
                ForEach(Array(warnings.enumerated()), id: \.element.id) { index, warning in
                    FullWarning(warning: warning)
                        .padding(.leading, 20)
                        // Room for the button that closes the page.
                        .padding(.trailing, 76)
                        .padding(.top, index == 0 ? 38 : 26)
                        .padding(.bottom, Stage.corner + 20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background { if index > 0 { WarningSheet(outline: outline) } }
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.4), in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(Text("Done"))
            .padding(.top, 33)
            .padding(.trailing, 16)
        }
        .foregroundStyle(Color(WarningColor.ink))
        .background(Color(WarningColor.paper))
        .presentationBackground(Color(WarningColor.paper))
        .presentationCornerRadius(Stage.corner)
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #else
        .frame(minWidth: 340, idealWidth: 420, minHeight: 320, idealHeight: 440)
        #endif
    }
}

private struct FullWarning: View {
    let warning: OfficialWarning

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            WarningTitle(summary: warning.summary, symbol: .title3.bold(), spacing: 10)
                .font(.title.bold())
                .tracking(-0.7)
                .padding(.bottom, 8)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
            if let region = warning.region { Text(verbatim: region) }
            Text(verbatim: warning.severityText)
            Text(verbatim: warning.agency)
            WarningLink(warning: warning, hasArrow: true)
                .fontWeight(.semibold)
        }
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
    }
}
