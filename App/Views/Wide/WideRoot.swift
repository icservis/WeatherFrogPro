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
            // The largest texts have the list all over it.
            .accessibilityHidden(true, isEnabled: stage.isPushed && stage.hasLargeText)
            .overlay { if stage.isPushed { back(stage) } }
            #if os(iOS)
            // The map reaches that edge, and a finger there moves the map.
            .overlay(alignment: .leading) { if hasEdge { edge } }
            #endif
            // More than the system's bar at the foot. The page stays, what lies on the map goes up with it.
            .environment(\.keyboardOnSheet, space.safeAreaInsets.bottom > 40 ? space.safeAreaInsets.bottom : 0)
            .ignoresSafeArea()
            ZStack(alignment: .topLeading) {
                if window.showsPlaces {
                    WidePlaces(
                        services: services, weather: weather, window: window, isSearchingHere: isSearchingHere,
                        stage: stage, selection: $selection, choose: choose)
                        // On a phone on its side with the largest texts, between what the system keeps free.
                        .frame(width: stage.isLow && stage.hasLargeText ? nil : stage.placesWidth)
                        .transition(reduceMotion ? .opacity : .move(edge: .leading))
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .placesSlide, value: window.showsPlaces)
            .ignoresSafeArea(.all, edges: stage.hasLargeText ? [] : .all)
        }
        .leavesClock(isCovered: window.isShowingRoad)
        .modifier(OwnAppearance())
        #if DEBUG
        // `-flatGlass YES`: a picture that the app draws of itself has no glass in it.
        .transformEnvironment(\.roundButtonGround) { ground in
            if UserDefaults.standard.bool(forKey: "flatGlass") { ground = Color.gray.opacity(0.35) }
        }
        #endif
        #if os(macOS)
        .modifier(SkyTitleBar())
        // Not drawn. The window has it in the menu of windows.
        .navigationTitle(weather.place.map(PlaceText.name) ?? "WeatherFrog")
        #endif
    }

    private func stage(_ space: GeometryProxy) -> WideStage {
        let insets = space.safeAreaInsets
        #if os(macOS)
        let isMac = !Self.isPadSample
        #else
        let isMac = false
        #endif
        return WideStage(
            size: CGSize(
                width: space.size.width + insets.leading + insets.trailing,
                height: space.size.height + insets.top + insets.bottom),
            hasPlacesOpen: window.hasPlacesOpen, isMac: isMac, bar: insets.trailing,
            lead: insets.leading, safeTop: Self.isPadSample ? 24 : insets.top,
            hasLargeText: typeSize.isAccessibilitySize, fold: space.uprightFold,
            isPushed: window.showsPlaces && !window.hasPlacesOpen, keyboard: keyboard(insets))
    }

    /// `-asPad YES` on the Mac, for pictures of an iPad's measures.
    private static var isPadSample: Bool {
        #if DEBUG && os(macOS)
        UserDefaults.standard.bool(forKey: "asPad")
        #else
        false
        #endif
    }

    /// It is among the insets, where otherwise only the bar at the foot is.
    private func keyboard(_ insets: EdgeInsets) -> CGFloat {
        #if DEBUG
        // `-sampleKeyboard 313`
        if window.isFinding, case let height = UserDefaults.standard.double(forKey: "sampleKeyboard"), height > 0 {
            return height
        }
        #endif
        // The bar at the foot is no higher than 34.
        return insets.bottom > 40 ? insets.bottom : 0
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
    private var hasEdge: Bool { !window.showsPlaces && !window.isShowingMap && !window.isShowingRoad }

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

#if os(macOS)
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
