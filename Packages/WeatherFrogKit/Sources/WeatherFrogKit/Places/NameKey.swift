import Foundation

/// The search form of a name: no accents, no capitals, no punctuation.
/// `Tools/towns/build.py` makes the keys in the town list the same way, so change both together.
enum NameKey {
    /// Letters that NFKD does not take apart.
    private static let special: [Unicode.Scalar: String] = [
        "ł": "l", "ø": "o", "đ": "d", "ð": "d", "þ": "th", "ß": "ss", "æ": "ae", "œ": "oe", "ı": "i",
    ]

    static func fold(_ text: String) -> String {
        var key = String.UnicodeScalarView()
        var gap = false
        func append(_ scalar: Unicode.Scalar) {
            switch scalar.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
                 .decimalNumber, .letterNumber, .otherNumber:
                if gap, !key.isEmpty { key.append(" ") }
                gap = false
                key.append(scalar)
            default:
                gap = true
            }
        }
        for scalar in text.decomposedStringWithCompatibilityMapping.unicodeScalars
        where scalar.properties.generalCategory != .nonspacingMark {
            for lower in scalar.properties.lowercaseMapping.unicodeScalars {
                if let replacement = special[lower] {
                    replacement.unicodeScalars.forEach(append)
                } else {
                    append(lower)
                }
            }
        }
        return String(key)
    }
}
