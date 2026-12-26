import SwiftUI

/// The user licence. Its words are in Licence.xcstrings, one key for each paragraph.
struct LicenceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LicenceText(key: LocalizedStringResource("licence.title", table: "Licence"))
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                LicenceContent()
            }
            .textSelection(.enabled)
            .padding()
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}

/// Everything under the title.
struct LicenceContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LicenceText(key: LocalizedStringResource("licence.intro", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.use.heading", table: "Licence"),
                text: LocalizedStringResource("licence.use.body", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.weather.heading", table: "Licence"),
                text: LocalizedStringResource("licence.weather.body", table: "Licence"))
            LicenceNotice()
            LicenceSection(
                heading: LocalizedStringResource("licence.emergencies.heading", table: "Licence"),
                text: LocalizedStringResource("licence.emergencies.body", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.reverseEngineering.heading", table: "Licence"),
                text: LocalizedStringResource("licence.reverseEngineering.body", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.warranty.heading", table: "Licence"),
                text: LocalizedStringResource("licence.warranty.body", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.end.heading", table: "Licence"),
                text: LocalizedStringResource("licence.end.body", table: "Licence"))
        }
    }
}

private struct LicenceText: View {
    let key: LocalizedStringResource

    var body: some View {
        Text(verbatim: String(localized: key))
    }
}

private struct LicenceSection: View {
    let heading: LocalizedStringResource
    let text: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LicenceText(key: heading)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            LicenceText(key: text)
        }
    }
}

/// Apple's required notice stays in English in every language. A translation may follow it.
private struct LicenceNotice: View {
    var body: some View {
        let translation = String(localized: LocalizedStringResource("licence.notice.translation", table: "Licence"))
        VStack(alignment: .leading, spacing: 8) {
            LicenceText(key: LocalizedStringResource("licence.notice", table: "Licence"))
                .font(.callout.bold())
            if !translation.isEmpty {
                Text(verbatim: translation)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.card), in: .rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.line)) }
    }
}
