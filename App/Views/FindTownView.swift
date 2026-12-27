import SwiftUI
import WeatherFrogKit

/// Search in the town list that comes with the app.
struct FindTownView: View {
    let places: PlacesModel
    let towns: TownList?
    /// Where the map starts.
    let start: Coordinate?
    let window: WindowState
    let choose: (Place) -> Void

    @State private var search: TownSearch
    @FocusState private var isTyping: Bool
    @Environment(\.dismiss) private var dismiss

    init(
        places: PlacesModel, towns: TownList?, start: Coordinate?, window: WindowState,
        choose: @escaping (Place) -> Void
    ) {
        self.places = places
        self.towns = towns
        self.start = start
        self.window = window
        self.choose = choose
        _search = State(initialValue: TownSearch(towns: towns))
    }

    var body: some View {
        @Bindable var search = search
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Name of a town", text: $search.text)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($isTyping)
                    .padding([.top, .horizontal])
                NavigationLink {
                    MapPinView(places: places, towns: towns, start: start) { place in
                        choose(place)
                        dismiss()
                    }
                } label: {
                    Label("Choose on a map", systemImage: "map")
                        .foregroundStyle(Color(.leafText))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding()
                TownResults(outcome: search.outcome, places: places) { place in
                    choose(place)
                    dismiss()
                }
            }
            // The whole height, or the field would stand in the middle while there are no results.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .navigationTitle("Find a town")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
            }
        }
        .foregroundStyle(Color(.ink))
        .presentationBackground(Color(.page))
        .onAppear {
            search.text = window.findWords
            isTyping = true
        }
        .onChange(of: search.text) { if window.isFinding { window.findWords = search.text } }
        #if os(macOS)
        .frame(minWidth: 360, idealWidth: 420, minHeight: 420, idealHeight: 480)
        #endif
    }
}

private struct TownResults: View {
    let outcome: TownSearch.Outcome
    let places: PlacesModel
    let choose: (Place) -> Void

    var body: some View {
        switch outcome {
        case .nothing:
            EmptyView()
        case .failed:
            Text("The town list could not be read.")
                .padding()
        case .found(let towns) where towns.isEmpty:
            Text("No town found. Very small villages are not in the list.")
                .multilineTextAlignment(.center)
                .padding()
        case .found(let towns):
            List(towns) { town in
                TownRow(town: town, places: places, choose: choose)
                    .listRowBackground(Color(.page))
            }
            .listStyle(.plain)
            // So that the keyboard does not leave large text a single row.
            .scrollDismissesKeyboard(.immediately)
            .scrollContentBackground(.hidden)
        }
    }
}

private struct TownRow: View {
    let town: Town
    let places: PlacesModel
    let choose: (Place) -> Void

    var body: some View {
        // A town with coordinates that are not on Earth cannot be shown.
        if let place = Place(town: town) {
            HStack {
                Button {
                    choose(place)
                } label: {
                    VStack(alignment: .leading) {
                        Text(verbatim: town.name(in: Locale.current.language))
                        TownArea(town: town)
                            .font(.caption)
                            .foregroundStyle(Color(.softText))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                PinButton(place: place, places: places)
            }
            // One element for each town: choosing it, with pinning among its actions.
            .accessibilityElement(children: .combine)
        }
    }
}

private struct TownArea: View {
    let town: Town

    var body: some View {
        if town.isPartOfCity {
            Text("Part of a town · \(PlaceText.area(of: town))", comment: "A district. The value is its region and country.")
        } else {
            Text(verbatim: PlaceText.area(of: town))
        }
    }
}

private struct PinButton: View {
    let place: Place
    let places: PlacesModel

    var body: some View {
        let isPinned = places.book.pinned.contains { $0.id == place.id }
        Button {
            places.pin(place)
        } label: {
            PinLabel(isPinned: isPinned)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .disabled(isPinned)
    }
}

/// Also on the map.
struct PinLabel: View {
    let isPinned: Bool

    var body: some View {
        Label { Self.title(isPinned: isPinned) } icon: { Image(systemName: isPinned ? "pin.fill" : "pin") }
    }

    static func title(isPinned: Bool) -> Text {
        isPinned
            ? Text("place.isPinned", comment: "State of a pin button after the place has been pinned.")
            : Text("Pin", comment: "Button that pins a place to the list, a verb.")
    }
}
