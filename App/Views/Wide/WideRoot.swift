import SwiftUI
import WeatherFrogKit

/// A wide window: the page, and the places beside it or pushed in from the edge.
struct WideRoot: View {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    let isSearchingHere: Bool
    @Binding var selection: Place.ID?
    /// A place that was found, not one of the list.
    let choose: (Place) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { space in
            let stage = stage(space)
            // Hours that are over go when the hour turns, with or without a new answer.
            TimelineView(QuarterHours()) { context in
                WidePage(
                    services: services, weather: weather, window: window,
                    search: isSearchingHere ? services.location : nil, frame: stage,
                    now: context.date + AppClock.offset, choose: choose)
            }
            .overlay { if stage.isPushed { back(stage) } }
            #if os(iOS)
            .overlay(alignment: .leading) { if !window.showsPlaces { edge } }
            #endif
            .ignoresSafeArea()
            ZStack(alignment: .topLeading) {
                if window.showsPlaces {
                    WidePlaces(services: services, window: window, isMac: stage.isMac, selection: $selection)
                        .frame(width: stage.placesWidth)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading))
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .placesSlide, value: window.showsPlaces)
        }
        .modifier(OwnAppearance())
        #if os(macOS)
        .modifier(SkyTitleBar())
        // Not drawn. The window has it in the menu of windows.
        .navigationTitle(weather.place.map(PlaceText.name) ?? "WeatherFrog")
        #endif
    }

    private func stage(_ space: GeometryProxy) -> WideStage {
        let insets = space.safeAreaInsets
        #if os(macOS)
        let isMac = true
        #else
        let isMac = false
        #endif
        return WideStage(
            size: CGSize(
                width: space.size.width + insets.leading + insets.trailing,
                height: space.size.height + insets.top + insets.bottom),
            hasPlacesOpen: window.hasPlacesOpen, isMac: isMac, bar: insets.trailing, safeTop: insets.top,
            hasLargeText: typeSize.isAccessibilitySize, fold: space.uprightFold,
            isPushed: window.showsPlaces && !window.hasPlacesOpen)
    }

    /// The page can be seen beside the list, and brings itself back.
    private func back(_ stage: WideStage) -> some View {
        Button { window.closePlaces() } label: {
            Color.clear.contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(PlacesToggleTitle(isShown: true).title)
        .padding(.leading, stage.placesWidth)
        #if os(iOS)
        .simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { drag in
            if abs(drag.translation.width) > 60 { window.closePlaces() }
        })
        #endif
    }

    #if os(iOS)
    /// From the edge the list can be pulled in, as beside every list of the system.
    private var edge: some View {
        Color.clear
            .frame(width: 20)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 10).onEnded { drag in
                if abs(drag.translation.width) > 40 { window.togglePlaces() }
            })
            .accessibilityHidden(true)
    }
    #endif
}

extension GeometryProxy {
    /// The middle of the fold of a half open iPhone Duo that is held on its side. Flat, it takes nothing.
    fileprivate var uprightFold: CGFloat? {
        #if os(iOS)
        if #available(iOS 27.1, *) {
            return reservedRegions(kind: .division)
                .first { $0.isActive && $0.frame.height > $0.frame.width }?.frame.midX
        }
        #endif
        return nil
    }
}

/// Today's list in the room of the places, until the new one is there.
private struct WidePlaces: View {
    let services: AppServices
    let window: WindowState
    let isMac: Bool
    @Binding var selection: Place.ID?

    /// Not the window's: the page that comes begins to watch before this one ends.
    @State private var id = UUID()

    var body: some View {
        list
            .listStyle(.sidebar)
            .background { Color(.sidebarBackground).ignoresSafeArea() }
            // The one that is highlighted could not be chosen, and choosing it brings the page back.
            .onAppear { if !window.hasPlacesOpen { selection = nil } }
    }

    private var sidebar: some View {
        PlacesSidebar(
            places: services.places, listWeather: services.listWeather, credit: services.credit, window: window,
            windowID: id, selection: $selection)
    }

    #if os(macOS)
    private var list: some View {
        VStack(spacing: 0) {
            FindButton { window.isFinding = true }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            sidebar
        }
        .overlay(alignment: .topTrailing) {
            // In the title row, over the safe area.
            toggle
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                .offset(x: -16, y: -48)
        }
    }
    #else
    private var list: some View {
        NavigationStack {
            sidebar
                .toolbar { ToolbarItem(placement: .topBarLeading) { toggle } }
        }
    }
    #endif

    private var toggle: some View {
        Button { window.togglePlaces() } label: {
            Label { PlacesToggleTitle(isShown: true) } icon: { Image(systemName: "list.bullet") }
                .labelStyle(.iconOnly)
                #if os(macOS)
                .font(.system(size: 15.5, weight: .semibold))
                .foregroundStyle(Color(.ink))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
                #endif
        }
    }
}

#if os(macOS)
private struct FindButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Find a town", systemImage: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(Color(.ink))
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 36)
                .background(Color(.ink).opacity(0.08), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }
}

/// The sky goes on up to the edge of the window, and the page names its place. An empty item keeps the row as high as
/// one with buttons, so that the window's own stand in the middle of it.
private struct SkyTitleBar: ViewModifier {
    func body(content: Content) -> some View {
        content
            .toolbar {
                if #available(macOS 26, *) {
                    ToolbarItem(placement: .primaryAction) { empty }.sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .primaryAction) { empty }
                }
            }
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .toolbar(removing: .title)
    }

    private var empty: some View {
        Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
    }
}
#endif
