import SwiftUI

/// The user licence. Its words are in Licence.xcstrings, one key for each paragraph.
struct LicenceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                LicenceText(key: "licence.title")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                LicenceText(key: "licence.intro")
                LicenceSection(heading: "licence.use.heading", text: "licence.use.body")
                LicenceSection(heading: "licence.weather.heading", text: "licence.weather.body")
                LicenceNotice()
                LicenceSection(heading: "licence.emergencies.heading", text: "licence.emergencies.body")
                LicenceSection(heading: "licence.reverseEngineering.heading", text: "licence.reverseEngineering.body")
                LicenceSection(heading: "licence.warranty.heading", text: "licence.warranty.body")
                LicenceSection(heading: "licence.end.heading", text: "licence.end.body")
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

extension String {
    fileprivate static func licence(_ key: String.LocalizationValue) -> String {
        String(localized: key, table: "Licence")
    }
}

private struct LicenceText: View {
    let key: String.LocalizationValue

    var body: some View {
        Text(verbatim: .licence(key))
    }
}

private struct LicenceSection: View {
    let heading: String.LocalizationValue
    let text: String.LocalizationValue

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
        let translation = String.licence("licence.notice.translation")
        VStack(alignment: .leading, spacing: 8) {
            LicenceText(key: "licence.notice")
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
