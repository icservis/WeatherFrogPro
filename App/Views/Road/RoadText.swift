import SwiftUI

/// The text styles of the page. On a Mac they are as large as on a phone, whose styles are larger than the Mac's own,
/// so that a picture made there shows what a phone shows.
enum RoadText {
    case title2, title3, body, callout, subheadline, footnote, caption, caption2

    fileprivate var style: Font.TextStyle {
        switch self {
        case .title2: .title2
        case .title3: .title3
        case .body: .body
        case .callout: .callout
        case .subheadline: .subheadline
        case .footnote: .footnote
        case .caption: .caption
        case .caption2: .caption2
        }
    }

    #if os(macOS)
    fileprivate var size: CGFloat {
        switch self {
        case .title2: 22
        case .title3: 20
        case .body: 17
        case .callout: 16
        case .subheadline: 15
        case .footnote: 13
        case .caption: 12
        case .caption2: 11
        }
    }

    #if SAMPLE_WEATHER
    /// As large as a phone writes it from the usual size on. A Mac does not scale its texts.
    fileprivate func size(_ type: DynamicTypeSize) -> CGFloat {
        let sizes: [CGFloat] = switch self {
        case .title2: [22, 24, 26, 28, 34, 39, 44, 50, 56]
        case .title3: [20, 22, 24, 26, 31, 37, 43, 49, 55]
        case .body: [17, 19, 21, 23, 28, 33, 40, 47, 53]
        case .callout: [16, 18, 20, 22, 26, 32, 38, 44, 51]
        case .subheadline: [15, 17, 19, 21, 25, 30, 36, 42, 49]
        case .footnote: [13, 15, 17, 19, 23, 27, 33, 38, 44]
        case .caption: [12, 14, 16, 18, 22, 26, 32, 37, 43]
        case .caption2: [11, 13, 15, 17, 20, 24, 29, 34, 40]
        }
        return sizes[DynamicTypeSize.allCases.filter { $0 > .large && $0 <= type }.count]
    }

    /// `-roadText drawn`: as small as in the chosen drawing, which was made with the styles of the Mac.
    fileprivate static let isAsDrawn = UserDefaults.standard.string(forKey: "roadText") == "drawn"
    /// `-roadTypeSize accessibility5`, for the few that take a font and not a view.
    fileprivate static let typeSize = DynamicTypeSize.allCases.first {
        String(describing: $0) == UserDefaults.standard.string(forKey: "roadTypeSize")
    } ?? .large
    #else
    fileprivate func size(_ type: DynamicTypeSize) -> CGFloat { size }

    fileprivate static let isAsDrawn = false
    fileprivate static let typeSize = DynamicTypeSize.large
    #endif
    #endif

    /// What `ScaledMetric` does on a phone, for the pictures of a Mac. 1 everywhere else.
    func growth(_ type: DynamicTypeSize) -> CGFloat {
        #if os(macOS)
        size(type) / size
        #else
        1
        #endif
    }
}

extension Font {
    static func road(_ text: RoadText) -> Font {
        #if os(macOS)
        text.font(RoadText.typeSize)
        #else
        .system(text.style)
        #endif
    }
}

extension View {
    /// The same for the text size of the view, so that `dynamicTypeSize` also holds in the pictures of a Mac.
    func roadFont(_ text: RoadText, _ weight: Font.Weight = .regular) -> some View {
        #if os(macOS)
        modifier(RoadScaledFont(text: text, weight: weight))
        #else
        font(.road(text).weight(weight))
        #endif
    }
}

#if os(macOS)
extension RoadText {
    fileprivate func font(_ type: DynamicTypeSize) -> Font {
        Self.isAsDrawn ? .system(style) : .system(size: size(type))
    }
}

private struct RoadScaledFont: ViewModifier {
    let text: RoadText
    let weight: Font.Weight

    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View { content.font(text.font(typeSize).weight(weight)) }
}
#endif
