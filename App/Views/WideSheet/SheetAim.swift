import SwiftUI
import WeatherFrogKit

/// Where the sheet would like to be scrolled to: to its foot, where a day has opened, or to the hours at its top.
/// It has no scroll view of its own, so it asks the page for it.
struct SheetAim: Equatable {
    let isFoot: Bool
    private let id = UUID()

    struct Key: PreferenceKey {
        static let defaultValue: SheetAim? = nil

        static func reduce(value: inout SheetAim?, nextValue: () -> SheetAim?) { value = value ?? nextValue() }
    }
}

extension View {
    /// On the scroll view around a `WideSheet`: goes where the sheet asks for. Whoever read its foot, where an opened
    /// day is, still does in a window of another size, and another place begins at the top.
    func followsSheet(_ position: Binding<ScrollPosition>, place: Place.ID?, window: CGSize) -> some View {
        modifier(FollowsSheet(position: position, place: place, window: window))
    }
}

private struct FollowsSheet: ViewModifier {
    @Binding var position: ScrollPosition
    let place: Place.ID?
    let window: CGSize

    @State private var aim: SheetAim?
    @State private var ends = Ends(isTop: true, isFoot: true)
    @State private var isStill = true
    /// Somebody scrolled to the foot, or a day opened there. A new size alone does not change it.
    @State private var isAtFoot = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Which ends of the page are in sight. Changes seldom while it scrolls.
    private struct Ends: Equatable {
        let isTop: Bool
        let isFoot: Bool

        init(isTop: Bool, isFoot: Bool) { (self.isTop, self.isFoot) = (isTop, isFoot) }

        init(_ space: ScrollGeometry) {
            let offset = space.contentOffset.y + space.contentInsets.top
            let room = space.contentSize.height + space.contentInsets.top + space.contentInsets.bottom
                - space.containerSize.height
            self.init(isTop: offset < 1, isFoot: offset > room - 1)
        }
    }

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(SheetAim.Key.self) { new in
                Task { @MainActor in aim = new }
            }
            .onScrollGeometryChange(for: Ends.self) { Ends($0) } action: { _, new in
                ends = new
            }
            .onScrollPhaseChange { _, phase, context in
                isStill = phase == .idle
                guard isStill else { return }
                let ends = Ends(context.geometry)
                // Where all of it is in sight nobody has chosen an end.
                if ends.isTop != ends.isFoot { isAtFoot = ends.isFoot }
            }
            .onChange(of: window) { if isAtFoot { aim = SheetAim(isFoot: true) } }
            .onChange(of: place) {
                isAtFoot = false
                position.scrollTo(edge: .top)
            }
            .task(id: aim) { await follow() }
    }

    /// A scroll view passes over a wish for a foot that has only just grown. So it is asked again until it moves.
    private func follow() async {
        guard let aim else { return }
        isAtFoot = aim.isFoot
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled, isStill else { return }
            // The size of the window may have been the last thing to change.
            if aim.isFoot ? ends.isFoot : ends.isTop { continue }
            withAnimation(reduceMotion ? nil : .dayOpens) { position.scrollTo(edge: aim.isFoot ? .bottom : .top) }
        }
    }
}
