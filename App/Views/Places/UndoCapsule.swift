import SwiftUI
import WeatherFrogKit

/// Says at the foot of a list which place was taken off, and brings it back. In the glass of the `FootBar`.
struct UndoCapsule: View {
    let places: PlacesModel
    let window: WindowState
    let palette: Palette
    /// As high as its words.
    @Binding var height: CGFloat

    @Environment(\.undoManager) private var undoManager
    @Environment(\.accessibilityVoiceOverEnabled) private var hasVoiceOver
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let removed = places.removed(in: window)
        ZStack {
            if let removed {
                capsule(removed)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 16)))
            }
        }
        .frame(maxWidth: FootStand.widest)
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.3), value: removed?.id)
        .onChange(of: removed?.id) {
            if let removed { Spoken.announce(Self.words(removed), isUrgent: true) }
        }
        .task(id: Stay(removed: removed?.id, hasVoiceOver: hasVoiceOver)) {
            #if DEBUG
            // `-removedPlace Praha`, for pictures.
            if removed == nil, let name = UserDefaults.standard.string(forKey: "removedPlace"),
                let spot = Coordinate(latitude: 0, longitude: 0) {
                let place = Place(kind: .pin(id: UUID(), name: name, near: nil), coordinate: spot)
                return window.removed = RemovedPlace(place: place, book: places.book)
            }
            #endif
            // Whoever listens needs longer to find it.
            guard removed != nil, !hasVoiceOver, (try? await Task.sleep(for: .seconds(6))) != nil else { return }
            window.removed = nil
        }
    }

    private struct Stay: Hashable {
        let removed: RemovedPlace.ID?
        let hasVoiceOver: Bool
    }

    private static func words(_ removed: RemovedPlace) -> String {
        String(
            localized: "\(PlaceText.name(removed.place)) removed",
            comment: "Over the end of the list of places, beside Undo. The value is the name of a place.")
    }

    private func capsule(_ removed: RemovedPlace) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: Self.words(removed))
                .wideText(.subheadline, weight: .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 10)
                .padding(.leading, 22)
            FootButton(
                item: FloatingCapsule.Item(
                    title: Text("Undo", comment: "Brings back the place that was just removed."),
                    symbol: "arrow.uturn.backward"
                ) { withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                    places.bringBack(removed, undo: undoManager)
                } },
                hasWord: true)
        }
        .padding(.trailing, FootStand.ends)
        .frame(minHeight: FootStand.height)
        .foregroundStyle(Color(palette.ink))
        // Round at its ends as the bar, also with more than two lines.
        .modifier(FootGround(palette: palette, shape: .rect(cornerRadius: FootStand.height / 2)))
        .modifier(FootShadow())
        .accessibilityElement(children: .contain)
    }
}
