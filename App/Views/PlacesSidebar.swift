import SwiftUI
import WeatherFrogKit

/// The pinned and recent places.
struct PlacesSidebar: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let credit: CreditModel
    let window: WindowState
    let windowID: UUID
    @Binding var selection: Place.ID?

    @Environment(\.isPlaceListAlone) private var isAlone
    @State private var isOnScreen = false
    @State private var renaming: Place?

    var body: some View {
        // Without the current location, which is told apart by its own row.
        let sharedNames = PlaceText.sharedNames(places.book.pinned + places.book.recent.map(\.place))
        List(selection: $selection) {
            Section {
                MyLocationRow(place: places.book.here?.place, weather: listWeather.rows[Place.hereID])
                    .modifier(PressSelects(id: Place.hereID, selection: $selection))
                    .tag(Place.hereID)
                    .modifier(PageRowBackground())
            }
            if !places.book.pinned.isEmpty {
                PinnedSection(
                    places: places, listWeather: listWeather, sharedNames: sharedNames,
                    selection: $selection, renaming: $renaming)
            }
            if !places.book.recent.isEmpty {
                RecentSection(
                    places: places, listWeather: listWeather, sharedNames: sharedNames,
                    selection: $selection, renaming: $renaming)
            }
        }
        .modifier(RenamePinAlert(places: places, pin: $renaming))
        .scrollContentBackground(.hidden)
        .background(Color(.sidebarBackground))
        #if os(macOS)
        .onDeleteCommand {
            if let selection, let place = places.book.place(withID: selection) {
                places.remove(place)
            }
        }
        #endif
        .safeAreaInset(edge: .bottom, spacing: 0) {
            WeatherCreditView(credit: credit.credit, isCompact: true)
                .frame(maxWidth: .infinity)
                .background(Color(.sidebarBackground))
        }
        #if SAMPLE_WEATHER
        .safeAreaInset(edge: .top, spacing: 0) { SampleBanner() }
        #endif
        .modifier(PlacesTitle(isShown: isAlone || !Self.hasWindowToolbar))
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .topBarLeading) {
                Button("Settings", systemImage: "gearshape") { window.isShowingSettings = true }
            }
            if places.book.pinned.count > 1 {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
            }
            #endif
            // Beside the weather on a Mac it stands over the list, not in the window's own toolbar.
            if isAlone || !Self.hasWindowToolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
                }
            }
        }
        .onAppear { isOnScreen = true }
        .onDisappear {
            isOnScreen = false
            // A view that is gone is not told of its own change any more.
            listWeather.watch(windowID, false)
        }
        .onChange(of: isWatched, initial: true) { listWeather.watch(windowID, isWatched) }
        .onChange(of: places.all) { listWeather.refresh() }
    }

    #if os(macOS)
    private static let hasWindowToolbar = true
    #else
    private static let hasWindowToolbar = false
    #endif

    private var isWatched: Bool {
        isOnScreen && window.attention != .hidden
    }
}

private struct PinnedSection: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let sharedNames: Set<String>
    @Binding var selection: Place.ID?
    @Binding var renaming: Place?

    var body: some View {
        Section {
            ForEach(places.book.pinned) { place in
                PlaceRow(
                    place: place, weather: listWeather.rows[place.id],
                    needsArea: sharedNames.contains(PlaceText.name(place)))
                    .modifier(PressSelects(id: place.id, selection: $selection))
                    .contextMenu { PinnedActions(place: place, places: places, renaming: $renaming) }
                    .swipeActions { PinnedActions(place: place, places: places, renaming: $renaming) }
            }
            .onMove { places.movePinned(fromOffsets: $0, toOffset: $1) }
            .modifier(PageRowBackground())
        } header: {
            // The system's grey is faint on the list's own colour.
            Text("Pinned")
                .foregroundStyle(Color(.softText))
        }
    }
}

private struct RecentSection: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let sharedNames: Set<String>
    @Binding var selection: Place.ID?
    @Binding var renaming: Place?

    var body: some View {
        Section {
            ForEach(places.book.recent, id: \.place.id) { entry in
                PlaceRow(
                    place: entry.place, weather: listWeather.rows[entry.place.id],
                    needsArea: sharedNames.contains(PlaceText.name(entry.place)))
                    .modifier(PressSelects(id: entry.place.id, selection: $selection))
                    .contextMenu { RecentActions(place: entry.place, places: places, renaming: $renaming) }
                    .swipeActions { RecentActions(place: entry.place, places: places, renaming: $renaming) }
            }
            .modifier(PageRowBackground())
        } header: {
            Text("Recent")
                .foregroundStyle(Color(.softText))
        }
    }
}

/// VoiceOver presses a row to open it. The Mac's list only listens to clicks and arrow keys.
private struct PressSelects: ViewModifier {
    let id: Place.ID
    @Binding var selection: Place.ID?

    func body(content: Content) -> some View {
        #if os(macOS)
        content.accessibilityAction { selection = id }
        #else
        content
        #endif
    }
}

extension EnvironmentValues {
    /// Whether the list has the window to itself. The window says so: inside the list's column the
    /// width class is compact on an iPad too.
    @Entry var isPlaceListAlone = false
}

/// The app's own colour behind the rows where the list stands alone. Beside the weather the system
/// draws them, or the selected one could not be told apart.
private struct PageRowBackground: ViewModifier {
    #if os(iOS)
    @Environment(\.isPlaceListAlone) private var isAlone

    func body(content: Content) -> some View {
        content.listRowBackground(isAlone ? Color(.page) : nil)
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

private struct PinnedActions: View {
    let place: Place
    let places: PlacesModel
    @Binding var renaming: Place?

    var body: some View {
        RenameButton(place: place, renaming: $renaming)
        Button("Unpin", systemImage: "pin.slash") { places.unpin(place) }
        Button("Remove", systemImage: "trash", role: .destructive) { places.remove(place) }
    }
}

private struct RecentActions: View {
    let place: Place
    let places: PlacesModel
    @Binding var renaming: Place?

    var body: some View {
        RenameButton(place: place, renaming: $renaming)
        Button("Pin", systemImage: "pin") { places.pin(place) }
        Button("Remove", systemImage: "trash", role: .destructive) { places.remove(place) }
    }
}

/// Only pins have names of their own.
private struct RenameButton: View {
    let place: Place
    @Binding var renaming: Place?

    var body: some View {
        if case .pin = place.kind {
            Button("Rename", systemImage: "pencil") { renaming = place }
        }
    }
}

/// Beside the weather on a Mac the window is named after the place.
private struct PlacesTitle: ViewModifier {
    let isShown: Bool

    func body(content: Content) -> some View {
        if isShown { content.navigationTitle("Places") } else { content }
    }
}
