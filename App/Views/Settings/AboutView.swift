import SwiftUI
import WeatherFrogKit

/// The pages behind the about page.
enum AboutPage: String {
    case licence, credits

    var title: LocalizedStringResource {
        switch self {
        case .licence: "User licence"
        case .credits: "Credits"
        }
    }
}

/// Whose the app is: version, owner and links.
struct AboutContent: View {
    let credit: CreditModel
    let palette: Palette
    /// Rows of 44 and not 52, for the Mac's window.
    var isPanel = false
    let open: (AboutPage) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: isPanel ? 0 : 4) {
                VersionLine()
                Text(verbatim: "© 2012–2026 IC Servis, s.r.o.")
                    .sheetText(.small)
            }
            .foregroundStyle(Color(palette.ink2))
            .padding(.bottom, isPanel ? 14 : 30)
            VStack(alignment: .leading, spacing: isPanel ? -8 : 0) {
                row(.licence)
                row(.credits)
                Link(destination: credit.credit.legalPageURL) {
                    Text("Weather data sources").sheetText(.body, .medium)
                }
                ForEach(SitePage.allCases, id: \.self) { page in
                    Link(destination: page.url) {
                        Text(page.title).sheetText(.body, .medium)
                    }
                }
            }
            .buttonStyle(RowButtonStyle(palette: palette, trailing: "arrow.up.right"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ page: AboutPage) -> some View {
        Button { open(page) } label: {
            Text(page.title).sheetText(.body, .medium)
        }
        .buttonStyle(RowButtonStyle(palette: palette, trailing: "chevron.forward"))
    }
}

private struct VersionLine: View {
    var body: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        Text("Version \(version) (\(build))", comment: "The version of the app, then its build number.")
            .sheetText(.small)
            .textSelection(.enabled)
    }
}

#if os(macOS)
/// The Mac's about window: the frog on the edge of the paper, under a sky that is always fair, because it says
/// nothing about the weather.
struct AboutView: View {
    let credit: CreditModel

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let palette = Palette(.sun, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        PanelWindow(size: CGSize(width: 340, height: 568), rim: 176, frog: 270, palette: palette) {
            VStack(alignment: .leading, spacing: 0) {
                PanelTitle(text: Text(verbatim: "WeatherFrog"))
                    .padding(.bottom, 4)
                AboutContent(credit: credit, palette: palette, isPanel: true) { openWindow(id: $0.rawValue) }
            }
            .padding(.top, 62)
            .padding(.horizontal, PanelTitle.margin)
        }
    }
}
#endif
