import Foundation

/// The pages of the app's own website that the app leads to.
enum SitePage: CaseIterable {
    case support, privacy

    var title: LocalizedStringResource {
        switch self {
        case .support: LocalizedStringResource("Support", comment: "Link to the page with help on the app's website.")
        case .privacy: LocalizedStringResource("Privacy policy", comment: "Link to that page on the app's website.")
        }
    }

    /// In the language of the app, which may be another one than that of the device. The site has the same two.
    var url: URL { url(isCzech: Bundle.main.preferredLocalizations.first == "cs") }

    func url(isCzech: Bool) -> URL {
        let page = switch self {
        case .support: "support"
        case .privacy: "privacy"
        }
        return URL(string: "https://weatherfrog.sebthe.dev/\(isCzech ? "cs/" : "")\(page)/")!
    }
}
