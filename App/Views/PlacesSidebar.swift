import SwiftUI
import WeatherFrogKit

/// The pinned and recent places.
struct PlacesSidebar: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let credit: CreditModel
    let window: WindowState
    let windowID: UUID
    let columnVisibility: NavigationSplitViewVisibility
    @Binding var selection: Place.ID?

    @State private var isOnScreen = false

    var body: some View {
        let sharedNames = PlaceText.sharedNames(places.all)
        List(selection: $selection) {
            if !places.book.pinned.isEmpty {
                PinnedSection(places: places, listWeather: listWeather, sharedNames: sharedNames)
            }
            if !places.book.recent.isEmpty {
                RecentSection(places: places, listWeather: listWeather, sharedNames: sharedNames)
            }
        }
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
        .navigationTitle("Places")
        .toolbar {
            #if os(iOS)
            if places.book.pinned.count > 1 {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
            }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
            }
        }
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .onChange(of: isWatched, initial: true) { listWeather.watch(windowID, isWatched) }
        .onChange(of: places.all) { listWeather.refresh() }
    }

    private var isWatched: Bool {
        isOnScreen && window.attention != .hidden && columnVisibility != .detailOnly
    }
}

private struct PinnedSection: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let sharedNames: Set<String>

    var body: some View {
        Section("Pinned") {
            ForEach(places.book.pinned) { place in
                PlaceRow(
                    place: place, weather: listWeather.rows[place.id],
                    needsArea: sharedNames.contains(PlaceText.name(place)))
                    .contextMenu { PinnedActions(place: place, places: places) }
                    .swipeActions { PinnedActions(place: place, places: places) }
            }
            .onMove { places.movePinned(fromOffsets: $0, toOffset: $1) }
            .modifier(PageRowBackground())
        }
    }
}

private struct RecentSection: View {
    let places: PlacesModel
    let listWeather: PlaceListWeather
    let sharedNames: Set<String>

    var body: some View {
        Section("Recent") {
            ForEach(places.book.recent, id: \.place.id) { entry in
                PlaceRow(
                    place: entry.place, weather: listWeather.rows[entry.place.id],
                    needsArea: sharedNames.contains(PlaceText.name(entry.place)))
                    .contextMenu { RecentActions(place: entry.place, places: places) }
                    .swipeActions { RecentActions(place: entry.place, places: places) }
            }
            .modifier(PageRowBackground())
        }
    }
}

/// The app's own colour behind the rows where the list stands alone. Beside the weather the system
/// draws them, or the selected one could not be told apart.
private struct PageRowBackground: ViewModifier {
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var widthClass

    func body(content: Content) -> some View {
        content.listRowBackground(widthClass == .compact ? Color(.page) : nil)
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}

private struct PinnedActions: View {
    let place: Place
    let places: PlacesModel

    var body: some View {
        Button("Unpin", systemImage: "pin.slash") { places.unpin(place) }
        Button("Remove", systemImage: "trash", role: .destructive) { places.remove(place) }
    }
}

private struct RecentActions: View {
    let place: Place
    let places: PlacesModel

    var body: some View {
        Button("Pin", systemImage: "pin") { places.pin(place) }
        Button("Remove", systemImage: "trash", role: .destructive) { places.remove(place) }
    }
}
