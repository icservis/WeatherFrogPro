import SwiftUI
import WeatherFrogKit

/// The credit that stands wherever weather is shown.
struct WeatherCreditView: View {
    let credit: CreditModel.Credit
    /// Side by side, for the foot of a list.
    var isCompact = false
    /// On a page in the colours of its weather: from edge to edge at its foot, smaller when compact.
    var palette: Palette?
    /// Where the page sets its own.
    var font: Font?

    var body: some View {
        switch credit {
        case .none:
            EmptyView()
        case .unavailable:
            CreditLines(isCompact: isCompact, palette: palette, font: font) {
                Text(verbatim: "\u{F8FF} Weather")
            } link: {
                SourcesLink(page: credit.legalPageURL)
            }
        case .service(let service):
            CreditLines(isCompact: isCompact, palette: palette, font: font) {
                CreditMark(service: service)
            } link: {
                SourcesLink(page: service.legalPageURL)
            }
        #if SAMPLE_WEATHER
        case .sample:
            CreditLines(isCompact: isCompact, palette: palette, font: font) {
                SampleMark()
            } link: {
                SourcesLink(page: credit.legalPageURL)
            }
        #endif
        }
    }
}

private struct SourcesLink: View {
    let page: URL

    var body: some View {
        Link(destination: page) {
            // A link centres the lines of its words, whatever stands around it.
            Text("Other data sources").multilineTextAlignment(.leading)
        }
    }
}

private struct CreditLines<Mark: View, LegalLink: View>: View {
    let isCompact: Bool
    let palette: Palette?
    let font: Font?
    @ViewBuilder let mark: Mark
    @ViewBuilder let link: LegalLink

    var body: some View {
        if let palette {
            // Under each other where both do not fit on one line.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { paletteLines(palette) }
                VStack(alignment: .leading, spacing: 4) { paletteLines(palette) }
            }
            .font(font ?? (isCompact ? .footnote : .subheadline))
            .foregroundStyle(Color(palette.ink))
        } else {
            lines
        }
    }

    @ViewBuilder private func paletteLines(_ palette: Palette) -> some View {
        mark
        Spacer(minLength: 0)
        link
            .underline()
            .foregroundStyle(Color(palette.ink2))
            .frame(minHeight: 44)
            .contentShape(.rect)
    }

    private var lines: some View {
        let layout = isCompact ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 4))
        return layout {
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
