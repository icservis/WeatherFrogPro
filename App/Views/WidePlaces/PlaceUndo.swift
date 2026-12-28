import Foundation
import WeatherFrogKit

/// A place that was taken off a list, and the book as it was before.
@MainActor
final class RemovedPlace: Identifiable {
    let place: Place
    let book: PlaceBook

    init(place: Place, book: PlaceBook) {
        self.place = place
        self.book = book
    }
}

extension PlacesModel {
    /// What a person does with a place on a list.
    func apply(_ action: PlaceAction, to place: Place, in window: WindowState, undo: UndoManager?) {
        switch action {
        // A new name has to be asked for first.
        case .rename: window.removed = nil
        case .pin: pin(place)
        case .unpin: unpin(place)
        case .remove: remove(place, in: window, undo: undo)
        }
    }

    /// Takes a place off the list. The system's undo brings it back and takes it off again, and for a while the list
    /// itself has a button for it.
    func remove(_ place: Place, in window: WindowState, undo: UndoManager?) {
        let removed = RemovedPlace(place: place, book: book)
        remove(place)
        // Done again from another page it needs no way back on the list.
        if window.showsPlaces { window.removed = removed }
        guard let undo else { return }
        undo.registerUndo(withTarget: removed) { [self] _ in
            // The manager does not hold its target.
            restore(removed.place, from: removed.book)
            undo.registerUndo(withTarget: self) { $0.remove(removed.place, in: window, undo: undo) }
        }
        undo.setActionName(String(localized: PlaceAction.remove.name))
    }

    /// The place that was taken off last in this window, unless it is back by another way.
    func removed(in window: WindowState) -> RemovedPlace? {
        window.removed.flatMap { book.place(withID: $0.place.id) == nil ? $0 : nil }
    }

    /// A phone has a page for its places. With the last one gone it stays as long as it offers the way back.
    func hasPage(in window: WindowState) -> Bool { !all.isEmpty || removed(in: window) != nil }

    /// By the button on the list. The system's undo then goes on with what was done before.
    func bringBack(_ removed: RemovedPlace, undo: UndoManager?) {
        undo?.removeAllActions(withTarget: removed)
        restore(removed.place, from: removed.book)
    }
}
