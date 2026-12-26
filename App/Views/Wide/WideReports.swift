import SwiftUI

/// How much of the warnings can be seen, from the rim to the paper over their foot. The rim comes up for them.
struct WideWarningsHeight: PreferenceKey {
    static let defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = value ?? nextValue() }
}

/// Nothing on the sheet has to scroll while no day is open. Not said while the list has moved the page aside, because
/// the mark stands elsewhere then.
struct WideSheetFits: PreferenceKey {
    static let defaultValue: Bool? = nil

    static func reduce(value: inout Bool?, nextValue: () -> Bool?) { value = value ?? nextValue() }
}

extension View {
    func wideWarningsHeight(_ height: CGFloat) -> some View {
        preference(key: WideWarningsHeight.self, value: height)
    }
}
