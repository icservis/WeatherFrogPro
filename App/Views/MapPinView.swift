import MapKit
import SwiftUI
import WeatherFrogKit

/// A place marked by hand. Only what was tapped is kept, and nothing is looked up with MapKit.
struct MapPinView: View {
    let places: PlacesModel
    let towns: TownList?
    let choose: (Place) -> Void

    @State private var position: MapCameraPosition
    @State private var middle: CLLocationCoordinate2D
    @State private var marked: Coordinate?
    @State private var draft: Place?
    @State private var name = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(places: PlacesModel, towns: TownList?, start: Coordinate?, choose: @escaping (Place) -> Void) {
        self.places = places
        self.towns = towns
        self.choose = choose
        // Without a place to start from, a view of Europe.
        let center = CLLocationCoordinate2D(latitude: start?.latitude ?? 50, longitude: start?.longitude ?? 12)
        let degrees: Double = start == nil ? 30 : 0.5
        _position = State(initialValue: .region(MKCoordinateRegion(
            center: center, span: MKCoordinateSpan(latitudeDelta: degrees, longitudeDelta: degrees))))
        _middle = State(initialValue: center)
        #if DEBUG
        // `-pinAt 48.21,16.37` for pictures, where the map cannot be tapped.
        let numbers = UserDefaults.standard.string(forKey: "pinAt")?.split(separator: ",").compactMap { Double($0) }
        if let numbers, numbers.count == 2 {
            _marked = State(initialValue: Coordinate(latitude: numbers[0], longitude: numbers[1]))
        }
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            MapReader { proxy in
                Map(position: $position) {
                    if let marked {
                        Marker(coordinate: CLLocationCoordinate2D(
                            latitude: marked.latitude, longitude: marked.longitude)
                        ) {
                            Text("map.marker", comment: "Title under the marker on the map: a pin, a noun.")
                        }
                        .tint(Color(.leaf))
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .onTapGesture { point in
                    if let tapped = proxy.convert(point, from: .local) { mark(tapped) }
                }
                .onMapCameraChange { middle = $0.region.center }
            }
            .frame(minHeight: 120)
            if dynamicTypeSize.isAccessibilitySize {
                // Large text needs more than the room under the map.
                ScrollView { controls }
            } else {
                controls
            }
        }
        .foregroundStyle(Color(.ink))
        .background(Color(.page))
        .navigationTitle("Choose on a map")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .task(id: marked) { await describe() }
        .onDisappear(perform: keepName)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            Button("Use the middle of the map", systemImage: "scope") { mark(middle) }
            if marked == nil {
                Text("Tap the map to set a pin.")
                    .foregroundStyle(Color(.softText))
            } else {
                // Not empty while the town is looked up, so that the line keeps its height.
                Text(verbatim: draft?.unnamedPinName() ?? " ")
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // There from the start: if it came with the pin, the map would shrink and slide
            // away under the finger.
            PinForm(places: places, draft: draft, name: $name, keepName: keepName, choose: choose)
                .disabled(draft == nil)
                // Own colours do not fade by themselves. Not while a town is looked up, which would flicker.
                .opacity(marked == nil ? 0.5 : 1)
        }
        .padding()
    }

    private func mark(_ tapped: CLLocationCoordinate2D) {
        // A map that went around the world counts on past 180 degrees.
        let longitude = tapped.longitude.remainder(dividingBy: 360)
        marked = Coordinate(latitude: tapped.latitude, longitude: longitude)
    }

    private func describe() async {
        guard let marked else { return }
        // At once, so that the name of the last pin does not stand under this one.
        if draft?.coordinate != marked {
            // A name given to a pin that was kept stays with that one.
            if isKept {
                keepName()
                name = ""
            }
            draft = nil
        }
        let near = try? await towns?.nearestTown(latitude: marked.latitude, longitude: marked.longitude)
        guard !Task.isCancelled, draft == nil else { return }
        draft = Place(kind: .pin(id: UUID(), name: nil, near: near), coordinate: marked)
    }

    private var isKept: Bool { places.book.pinned.contains { $0.id == draft?.id } }

    /// A name typed after pinning belongs to the pin too. Here and not in the form, which goes away only
    /// after the name has been emptied for the next pin.
    private func keepName() {
        guard isKept, case .pin(let id, _, _) = draft?.kind else { return }
        places.rename(pin: id, to: name)
    }
}

private struct PinForm: View {
    let places: PlacesModel
    let draft: Place?
    @Binding var name: String
    let keepName: () -> Void
    let choose: (Place) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let buttons = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
        let isPinned = places.book.pinned.contains { $0.id == draft?.id }
        VStack(spacing: 8) {
            TextField("Your own name (optional)", text: $name)
                .textFieldStyle(.roundedBorder)
            buttons {
                Button {
                    keepName()
                    if let named { choose(named) }
                } label: {
                    ProminentTitle("Show weather")
                }
                .buttonStyle(.borderedProminent)
                Button {
                    if let named { places.pin(named) }
                } label: {
                    PinLabel(isPinned: isPinned)
                }
                .buttonStyle(.bordered)
                .disabled(isPinned)
            }
        }
        .onSubmit(keepName)
    }

    /// The pin with the name that was typed.
    private var named: Place? {
        guard let draft, case .pin(let id, _, let near) = draft.kind else { return nil }
        return Place(kind: .pin(id: id, name: Place.ownName(name), near: near), coordinate: draft.coordinate)
    }
}
