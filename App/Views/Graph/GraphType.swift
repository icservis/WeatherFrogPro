import SwiftUI

/// The sizes of the chart's texts. The chart places every word itself, so it has to know them.
struct GraphType: Sendable, Hashable {
    /// As the system's title 2, headline, subheadline and footnote.
    let title, name, body, small: CGFloat

    init(_ size: DynamicTypeSize = .large) {
        (title, name, body, small) = switch size {
        case .xSmall: (19, 14, 12, 12)
        case .small: (20, 15, 13, 12)
        case .medium: (21, 16, 14, 12)
        case .large: (22, 17, 15, 13)
        case .xLarge: (24, 19, 17, 15)
        case .xxLarge: (26, 21, 19, 17)
        case .xxxLarge: (28, 23, 21, 19)
        case .accessibility1: (34, 28, 25, 23)
        case .accessibility2: (39, 33, 30, 27)
        case .accessibility3: (44, 40, 36, 33)
        case .accessibility4: (50, 47, 42, 38)
        case .accessibility5: (56, 53, 49, 44)
        @unknown default: (22, 17, 15, 13)
        }
    }

    var titleLine: CGFloat { (title * 28 / 22).rounded() }
    var nameLine: CGFloat { (name * 22 / 17).rounded() }
    var figureLine: CGFloat { (name * 20 / 17).rounded() }
    var bodyLine: CGFloat { (body * 20 / 15).rounded() }
    var smallLine: CGFloat { (small * 16 / 13).rounded() }
}

/// One way of writing on the chart, the same for measuring and for drawing.
struct GraphFont: Sendable, Hashable {
    enum Weight: Sendable, Hashable { case regular, medium, semibold }

    var size: CGFloat
    var weight: Weight
    var tracking: CGFloat = 0

    func width(_ text: String) -> CGFloat { attributed(text).size().width.rounded(.up) }

    private func attributed(_ text: String) -> NSAttributedString {
        #if os(macOS)
        let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: [.regular, .medium, .semibold][index])
        #else
        let font = UIFont.monospacedDigitSystemFont(ofSize: size, weight: [.regular, .medium, .semibold][index])
        #endif
        return NSAttributedString(string: text, attributes: [.font: font, .kern: tracking])
    }

    /// How many lines some words take in a width.
    func lines(_ text: String, width: CGFloat) -> Int {
        let line = height(text, .greatestFiniteMagnitude)
        return line > 0 ? max(1, Int((height(text, width) / line).rounded())) : 1
    }

    private func height(_ text: String, _ width: CGFloat) -> CGFloat {
        attributed(text).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin,
            context: nil).height
    }

    var font: Font {
        .system(size: size, weight: [.regular, .medium, .semibold][index]).monospacedDigit()
    }

    private var index: Int {
        switch weight {
        case .regular: 0
        case .medium: 1
        case .semibold: 2
        }
    }
}

extension GraphType {
    var hourFont: GraphFont { GraphFont(size: small, weight: .medium) }
    var smallFont: GraphFont { GraphFont(size: small, weight: .semibold) }
    var sumFont: GraphFont { GraphFont(size: small, weight: .semibold, tracking: -0.01 * small) }
    var nameFont: GraphFont { GraphFont(size: name, weight: .semibold, tracking: -0.02 * name) }
}
