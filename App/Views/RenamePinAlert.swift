import SwiftUI
import WeatherFrogKit

/// Asks for a new name of the pin that `pin` holds. An empty one gives it back the name of its town.
struct RenamePinAlert: ViewModifier {
    let places: PlacesModel
    @Binding var pin: Place?

    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .alert("Name of the place", isPresented: $pin.isPresent, presenting: pin) { pin in
                TextField(pin.unnamedPinName(), text: $name)
                Button("Rename") {
                    if case .pin(let id, _, _) = pin.kind { places.rename(pin: id, to: name) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: pin) {
                if case .pin(_, let own, _) = pin?.kind { name = own ?? "" }
            }
    }
}

private extension Optional {
    /// For presentations: setting it to `false` empties the value.
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
