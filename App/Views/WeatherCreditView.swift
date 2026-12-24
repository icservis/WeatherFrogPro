import SwiftUI
import WeatherFrogKit

/// The credit that stands wherever weather is shown.
struct WeatherCreditView: View {
    let credit: WeatherModel.Credit

    var body: some View {
        switch credit {
        case .none:
            EmptyView()
        case .unavailable:
            CreditLines {
                Text(verbatim: "\u{F8FF} Weather")
            } link: {
                if let url = URL(string: "https://weatherkit.apple.com/legal-attribution.html") {
                    Link("Other data sources", destination: url)
                }
            }
        case .service(let service):
            CreditLines {
                CreditMark(service: service)
            } link: {
                Link("Other data sources", destination: service.legalPageURL)
            }
        }
    }
}

private struct CreditLines<Mark: View, LegalLink: View>: View {
    @ViewBuilder let mark: Mark
    @ViewBuilder let link: LegalLink

    var body: some View {
        VStack(spacing: 4) {
            mark
            link
                .foregroundStyle(Color(.leafText))
        }
        .font(.footnote)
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
