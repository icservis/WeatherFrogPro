import Foundation

/// The texts of one language. A `locale:` argument does not choose the language of a localised string,
/// the bundle does, so the bundle of the wanted language is opened by itself.
struct Wording {
    let bundle: Bundle
    /// Of the language, for its plural rules.
    let locale: Locale

    /// English when there are no texts in the language of `locale`.
    init(for locale: Locale) {
        let wanted = locale.language.languageCode?.identifier
        let code = #bundle.localizations.first { $0 == wanted } ?? "en"
        bundle = #bundle.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:)) ?? #bundle
        self.locale = Locale(identifier: code)
    }
}
