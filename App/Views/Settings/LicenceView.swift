import SwiftUI
import WeatherFrogKit

/// The user licence. Its words are in Licence.xcstrings, one key for each paragraph.
struct LicenceContent: View {
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            LicenceText(key: LocalizedStringResource("licence.intro", table: "Licence"))
            LicenceSection(
                heading: LocalizedStringResource("licence.use.heading", table: "Licence"),
                text: LocalizedStringResource("licence.use.body", table: "Licence"), palette: palette)
            LicenceSection(
                heading: LocalizedStringResource("licence.weather.heading", table: "Licence"),
                text: LocalizedStringResource("licence.weather.body", table: "Licence"), palette: palette)
            LicenceNotice(palette: palette)
                .padding(.top, 14 - 26)
                .padding(.bottom, 22 - 26)
            LicenceSection(
                heading: LocalizedStringResource("licence.emergencies.heading", table: "Licence"),
                text: LocalizedStringResource("licence.emergencies.body", table: "Licence"), palette: palette)
            LicenceSection(
                heading: LocalizedStringResource("licence.reverseEngineering.heading", table: "Licence"),
                text: LocalizedStringResource("licence.reverseEngineering.body", table: "Licence"), palette: palette)
            LicenceSection(
                heading: LocalizedStringResource("licence.warranty.heading", table: "Licence"),
                text: LocalizedStringResource("licence.warranty.body", table: "Licence"), palette: palette)
            LicenceSection(
                heading: LocalizedStringResource("licence.end.heading", table: "Licence"),
                text: LocalizedStringResource("licence.end.body", table: "Licence"), palette: palette)
        }
        .foregroundStyle(Color(palette.ink))
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LicenceText: View {
    let key: LocalizedStringResource
    var weight = Font.Weight.regular
    /// In every language.
    var isEnglish = false

    var body: some View {
        Text(verbatim: isCzech ? text.keepingShortCzechWords : text)
            .sheetText(.body, weight)
    }

    private var text: String { String(localized: key) }
    private var isCzech: Bool { !isEnglish && Bundle.main.preferredLocalizations.first == "cs" }
}

private struct LicenceSection: View {
    let heading: LocalizedStringResource
    let text: LocalizedStringResource
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GroupTitle(text: Text(verbatim: String(localized: heading)), isStrong: true, palette: palette)
            LicenceText(key: text)
        }
    }
}

/// Apple's two required notices, for the weather and for the roads, stay in English in every language. A translation
/// may follow each.
private struct LicenceNotice: View {
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NoticeWords(
                notice: LocalizedStringResource("licence.notice", table: "Licence"),
                translation: LocalizedStringResource("licence.notice.translation", table: "Licence"))
            NoticeWords(
                notice: LocalizedStringResource("licence.notice.road", table: "Licence"),
                translation: LocalizedStringResource("licence.notice.road.translation", table: "Licence"))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(Well(corner: 28, palette: palette))
        // Its words stand under those around it.
        .padding(.horizontal, -14)
    }
}

private struct NoticeWords: View {
    let notice: LocalizedStringResource
    let translation: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LicenceText(key: notice, weight: .semibold, isEnglish: true)
            if !String(localized: translation).isEmpty {
                LicenceText(key: translation)
            }
        }
    }
}

#if os(macOS)
/// The licence in a window of its own.
struct LicenceView: View {
    var body: some View {
        PaperWindow(title: Text(AboutPage.licence.title)) { LicenceContent(palette: $0) }
    }
}
#endif
