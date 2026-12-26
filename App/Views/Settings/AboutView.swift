import SwiftUI

/// What the app is and whose, with the way to its licence and credits.
struct AboutView: View {
    let credit: CreditModel

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                FrogView(isAwake: true)
                    .frame(maxWidth: 240)
                Text(verbatim: "WeatherFrog")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                AboutContent(credit: credit)
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        #if os(iOS)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// Version, owner and links.
struct AboutContent: View {
    let credit: CreditModel
    /// Opens a page behind this one where neither a navigation stack nor a window does.
    var open: ((AboutPage) -> Void)?

    var body: some View {
        VStack(spacing: 8) {
            VersionLine()
            Text(verbatim: "© 2013–2026 IC Servis, s.r.o.")
                .font(.footnote)
                .foregroundStyle(Color(.softText))
            VStack(spacing: 4) {
                AboutPageLink(page: .licence, credit: credit, open: open)
                AboutPageLink(page: .credits, credit: credit, open: open)
                Link("Weather data sources", destination: credit.credit.legalPageURL)
                    .frame(minHeight: rowHeight)
            }
            .foregroundStyle(Color(.leafText))
            .padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var rowHeight: CGFloat {
        #if os(iOS)
        44
        #else
        24
        #endif
    }
}

private struct VersionLine: View {
    var body: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        Text("Version \(version) (\(build))", comment: "The version of the app, then its build number.")
            .font(.subheadline)
            .textSelection(.enabled)
    }
}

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

/// Pushed on a phone, a window of its own on a Mac.
private struct AboutPageLink: View {
    let page: AboutPage
    let credit: CreditModel
    let open: ((AboutPage) -> Void)?

    #if os(macOS)
    @Environment(\.openWindow) private var openWindow
    #endif

    var body: some View {
        if let open {
            Button { open(page) } label: {
                Text(page.title)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
        } else {
            link
        }
    }

    @ViewBuilder private var link: some View {
        #if os(macOS)
        Button { openWindow(id: page.rawValue) } label: { Text(page.title) }
            .buttonStyle(.link)
            .frame(minHeight: 24)
        #else
        NavigationLink {
            switch page {
            case .licence: LicenceView()
            case .credits: CreditsView(credit: credit)
            }
        } label: {
            Text(page.title)
                .frame(minHeight: 44)
        }
        #endif
    }
}
