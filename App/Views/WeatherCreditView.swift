import SwiftUI
import WeatherFrogKit

/// The credit that stands wherever weather is shown.
struct WeatherCreditView: View {
    let credit: CreditModel.Credit
    /// Side by side, for the foot of a list.
    var isCompact = false

    var body: some View {
        switch credit {
        case .none:
            EmptyView()
        case .unavailable:
            CreditLines(isCompact: isCompact) {
                Text(verbatim: "\u{F8FF} Weather")
            } link: {
                if let url = URL(string: "https://weatherkit.apple.com/legal-attribution.html") {
                    Link("Other data sources", destination: url)
                }
            }
        case .service(let service):
            CreditLines(isCompact: isCompact) {
                CreditMark(service: service)
            } link: {
                Link("Other data sources", destination: service.legalPageURL)
            }
        }
    }
}

private struct CreditLines<Mark: View, LegalLink: View>: View {
    let isCompact: Bool
    @ViewBuilder let mark: Mark
    @ViewBuilder let link: LegalLink

    var body: some View {
        let layout = isCompact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 4))
        layout {
            mark
            link
                .foregroundStyle(Color(.leafText))
        }
        .font(.footnote)
        .padding(isCompact ? 8 : 0)
    }
}

private struct CreditMark: View {
    let service: WeatherCredit

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .footnote) private var height = 16

    var body: some View {
        AsyncImage(url: colorScheme == .dark ? service.markOnDarkURL : service.markOnLightURL) { image in
            image
                .resizable()
                .scaledToFit()
                .frame(height: height)
        } placeholder: {
            Text(verbatim: service.serviceName)
        }
        // On the whole view: a label on the loaded image alone does not reach VoiceOver.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: service.serviceName))
        .accessibilityAddTraits(.isImage)
    }
}
