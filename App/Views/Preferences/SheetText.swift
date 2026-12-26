import SwiftUI

/// The texts of the settings and of the pages behind them. They are as large on the Mac as on a phone, whose
/// text styles are larger than the Mac's own.
enum SheetText {
    case body, small, smallest

    fileprivate var font: Font {
        #if os(macOS)
        switch self {
        case .body: .system(size: 17)
        case .small: .system(size: 15)
        case .smallest: .system(size: 13)
        }
        #else
        switch self {
        case .body: .body
        case .small: .subheadline
        case .smallest: .footnote
        }
        #endif
    }
}

extension View {
    /// Lines as far apart as drawn. SwiftUI alone sets them 2 pt closer.
    func sheetText(_ text: SheetText, _ weight: Font.Weight = .regular) -> some View {
        self
            .font(text.font.weight(weight))
            .lineSpacing(2)
            .padding(.vertical, 1)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The name of a group on a sheet.
struct GroupTitle: View {
    let text: Text
    /// Of a paragraph that is read with it, not of controls or facts.
    var isStrong = false
    let palette: Palette

    var body: some View {
        text
            .sheetText(.body, .semibold)
            .foregroundStyle(Color(isStrong ? palette.ink : palette.ink2))
            .accessibilityAddTraits(.isHeader)
    }
}
