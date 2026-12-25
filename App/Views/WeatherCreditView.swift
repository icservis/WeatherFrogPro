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
                Link("Other data sources", destination: credit.legalPageURL)
            }
        case .service(let service):
            CreditLines(isCompact: isCompact) {
                CreditMark(service: service)
            } link: {
                Link("Other data sources", destination: service.legalPageURL)
            }
        #if SAMPLE_WEATHER
        case .sample:
            CreditLines(isCompact: isCompact) {
                SampleMark()
            } link: {
                Link("Other data sources", destination: credit.legalPageURL)
            }
        #endif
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

#if SAMPLE_WEATHER
/// Where the mark of the service would stand. Never its mark or name on made-up weather.
private struct SampleMark: View {
    @ScaledMetric(relativeTo: .footnote) private var height = 16

    var body: some View {
        Text(verbatim: "MARK")
            .frame(width: height * 4.75, height: height)
            .overlay {
                Rectangle().strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
            }
            .foregroundStyle(Color(.ink))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "MARK"))
            .accessibilityAddTraits(.isImage)
    }
}
#endif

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
