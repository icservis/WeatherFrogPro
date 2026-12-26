import Foundation
import WeatherFrogKit

extension PlacesModel {
    /// Takes a place off the list, which can be undone and done again.
    func remove(_ place: Place, undo: UndoManager?) {
        let old = book
        remove(place)
        guard let undo else { return }
        undo.registerUndo(withTarget: self) { places in
            places.restore(place, from: old)
            undo.registerUndo(withTarget: places) { $0.remove(place, undo: undo) }
        }
        undo.setActionName(String(localized: PlaceAction.remove.name))
    }
}
