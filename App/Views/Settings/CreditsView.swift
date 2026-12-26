import SwiftUI

/// Whose data the app uses.
struct CreditsContent: View {
    let credit: CreditModel
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            section(Text("Towns"), text: Text("Town list from GeoNames, CC BY 4.0, changed")) {
                if let site = URL(string: "https://www.geonames.org") {
                    // Smaller rather than on two lines, where a hyphen would make it another address.
                    Link(destination: site) {
                        Text(verbatim: "geonames.org").lineLimit(1).minimumScaleFactor(0.5)
                    }
                        .accessibilityLabel(Text("GeoNames website", comment: "Spoken name of the link geonames.org."))
                }
                if let licence = URL(string: "https://creativecommons.org/licenses/by/4.0/") {
                    Link("Licence CC BY 4.0", destination: licence)
                }
            }
            section(
                Text("Weather"),
                text: Text("Forecasts, current weather and official warnings come from Apple Weather.")
            ) {
                Link("Weather data sources", destination: credit.credit.legalPageURL)
            }
        }
        .foregroundStyle(Color(palette.ink))
        .buttonStyle(QuietLinkStyle(palette: palette, hasArrow: true))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func section(_ title: Text, text: Text, @ViewBuilder links: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupTitle(text: title, palette: palette)
                .padding(.bottom, 4)
            text.sheetText(.body)
            links()
        }
    }
}

#if os(macOS)
/// The credits in a window of their own.
struct CreditsView: View {
    let credit: CreditModel

    var body: some View {
        PaperWindow(title: Text(AboutPage.credits.title)) { CreditsContent(credit: credit, palette: $0) }
    }
}
#endif
