import SwiftUI

/// The texts of a wide page. They are as large on the Mac as on an iPad, whose text styles are larger than the
/// Mac's own.
enum WideText {
    case title, title2, title3, body, subheadline, footnote

    /// The usual size, and the height of a line as drawn.
    fileprivate var size: CGFloat {
        switch self {
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .body: 17
        case .subheadline: 15
        case .footnote: 13
        }
    }

    fileprivate var line: CGFloat {
        switch self {
        case .title: 34
        case .title2: 28
        case .title3: 25
        case .body: 23
        case .subheadline: 20
        case .footnote: 16
        }
    }

    fileprivate var tracking: CGFloat {
        switch self {
        case .title: -0.7
        case .title2: -0.44
        case .title3: -0.4
        case .body: -0.25
        case .subheadline: -0.15
        case .footnote: 0
        }
    }

    #if os(iOS)
    fileprivate var style: Font.TextStyle {
        switch self {
        case .title: .title
        case .title2: .title2
        case .title3: .title3
        case .body: .body
        case .subheadline: .subheadline
        case .footnote: .footnote
        }
    }

    fileprivate var platformStyle: UIFont.TextStyle {
        switch self {
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .body: .body
        case .subheadline: .subheadline
        case .footnote: .footnote
        }
    }
    #endif
}

extension Font {
    static func wide(_ text: WideText) -> Font {
        #if os(iOS)
        .system(text.style)
        #else
        .system(size: text.size)
        #endif
    }
}

extension View {
    /// Font, tracking and the drawn height of a line, for one line and for more.
    func wideText(_ text: WideText, weight: Font.Weight = .regular) -> some View {
        self
            .font(.wide(text).weight(weight))
            .tracking(text.tracking)
            .modifier(WideLine(text: text))
    }
}

private struct WideLine: ViewModifier {
    let text: WideText

    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var typeSize

    private var size: CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(typeSize))
        return UIFont.preferredFont(forTextStyle: text.platformStyle, compatibleWith: traits).pointSize
    }
    #else
    private var size: CGFloat { text.size }
    #endif

    func body(content: Content) -> some View {
        let size = size
        content.modifier(LineHeight(style: WideType.Style(size: size, line: text.line * size / text.size)))
    }
}
