import SwiftUI

extension View {
    /// `onChange` for what must be right in the end: told once, right after the frame, with the last value.
    ///
    /// SwiftUI's own leaves changes out when a value changes more than twice in one frame ("tried to update multiple
    /// times per frame"), also the last of them, and nobody hears of it later.
    /// - Parameter action: gets the value that it was told before, at first `nil`.
    func onLastChange<Value: Equatable & Sendable>(
        of value: Value, perform action: @escaping (_ old: Value?, _ new: Value) -> Void
    ) -> some View {
        background { LastChange(value: value, action: action) }
    }
}

/// Nothing to be seen, but a view: a modifier that hands on its content is never asked for its body.
private struct LastChange<Value: Equatable & Sendable>: View {
    let value: Value
    let action: (Value?, Value) -> Void

    @State private var teller = ChangeTeller<Value>()

    var body: some View {
        let _ = teller.hear(value, action)
        Color.clear.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Hears every value while the views are made, and changes nothing before that is over.
@MainActor
final class ChangeTeller<Value: Equatable & Sendable> {
    private var told: Value?
    private var last: (value: Value, action: (Value?, Value) -> Void)?
    private var isWaiting = false

    func hear(_ value: Value, _ action: @escaping (Value?, Value) -> Void) {
        last = (value, action)
        guard !isWaiting, value != told else { return }
        isWaiting = true
        Task {
            isWaiting = false
            guard let last, last.value != told else { return }
            let old = told
            told = last.value
            last.action(old, last.value)
        }
    }
}
