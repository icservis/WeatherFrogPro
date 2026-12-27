import Foundation

/// The one line of words a widget has room for. A sentence is said in full or not at all: "Stops at 10:00"
/// alone would hide the rain that comes back at noon.
public enum WidgetLine: Sendable, Hashable {
    case sentence(String)
    /// The weather in a word or two, with the high and the low beside it.
    case nameWithRange
    case name

    public enum Family: Sendable, Hashable, CaseIterable {
        case small, medium, large, rectangular
    }

    /// - Parameters:
    ///   - hasRange: high and low are known.
    ///   - fits: whether a choice has room. The last resort, the name alone, is not asked about.
    public static func choice(
        for family: Family, sentences: [String], hasRange: Bool, fits: (WidgetLine) -> Bool
    ) -> WidgetLine {
        var choices: [WidgetLine] = []
        if family == .large, sentences.count > 1 {
            choices.append(.sentence(sentences.joined(separator: " ")))
        }
        if let first = sentences.first { choices.append(.sentence(first)) }
        // Large has high and low beside the number. Elsewhere only the Lock Screen has a line for them.
        if family == .rectangular, hasRange { choices.append(.nameWithRange) }
        return choices.first(where: fits) ?? .name
    }
}

extension String {
    /// Short words that must not stand at the end of a line, in English and Czech.
    private static let leaning: Set<Substring> = ["at", "to", "from", "until", "by", "v", "ve", "od", "do", "o"]

    /// Words of one letter that are short words in Czech only. In English "a" would hold too much together.
    private static let leaningInCzech: Set<Substring> = ["k", "s", "z", "u", "a", "i"]

    /// The same text with a space that does not break after every such word.
    public var keepingShortWords: String { keeping(Self.leaning) }

    /// The same for a longer text in Czech, where no word of one letter may stand at the end of a line.
    public var keepingShortCzechWords: String { keeping(Self.leaning.union(Self.leaningInCzech)) }

    private func keeping(_ leaning: Set<Substring>) -> String {
        let words = split(separator: " ", omittingEmptySubsequences: false)
        var text = ""
        for (index, word) in words.enumerated() {
            text += word
            guard index < words.count - 1 else { break }
            text += leaning.contains(Substring(word.lowercased())) ? "\u{a0}" : " "
        }
        return text
    }
}
