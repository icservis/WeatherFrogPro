import SwiftUI
import WeatherFrogKit

/// Lays the page "Weather on the road" over all of a window. Out here it stays when a phone is turned or the window
/// gets another size, which changes the pages below.
struct UnderRoad: ViewModifier {
    let services: AppServices
    let window: WindowState

    /// The road has come up all the way.
    @State private var isUp = false
    /// Where VoiceOver was on the page below.
    @State private var spoken = SpokenPlace()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let isCovered = window.isShowingRoad
        ZStack {
            content
                // Or Tab would reach what is under the road, where Delete removes a place unseen. Not while the road
                // comes up: what is disabled is drawn paler, which would be seen.
                .disabled(isCovered && isUp)
                // Not `accessibilityHidden(isCovered)`: a `false` out here would show what is hidden further in.
                .accessibilityHidden(true, isEnabled: isCovered)
                // What is typed on the road moves nothing below.
                .ignoresSafeArea(.keyboard, edges: isCovered ? .bottom : [])
            // The safe area is read outside of what moves, as with the chart.
            GeometryReader { space in
                let insets = space.safeAreaInsets
                ZStack {
                    if isCovered {
                        RoadCover(services: services, window: window)
                            .accessibilityElement(children: .contain)
                            .transition(reduceMotion ? .opacity : AnyTransition(
                                RisesFromBelow(way: space.size.height + insets.top + insets.bottom)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.smooth(duration: 0.4), value: isCovered)
            }
        }
        .onChange(of: isCovered) {
            putKeysAway()
            if isCovered { spoken.remember() } else { spoken.goBack() }
        }
        .task(id: isCovered) {
            isUp = false
            guard isCovered, (try? await Task.sleep(for: .seconds(0.4))) != nil else { return }
            isUp = true
            // What has taken them on the way up would keep them.
            putKeysAway()
        }
    }
}

/// The page with the drive of its window. The drive goes with it.
private struct RoadCover: View {
    private struct Sight: Hashable {
        let attention: Attention
        let wakes: Int
    }

    let services: AppServices
    let window: WindowState

    @State private var model: RoadModel
    /// Where the page is asked to rest. From there a finger moves it.
    @State private var rest = RoadStage.Rest.start

    init(services: AppServices, window: WindowState) {
        self.services = services
        self.window = window
        _model = State(initialValue: services.makeRoadModel())
    }

    var body: some View {
        let actions = RoadActions(
            model, rest: $rest, askForLocation: { services.location.ask() }, close: { window.isShowingRoad = false })
        TimelineView(Minutes()) { context in
            RoadPage(
                state: RoadPageState(
                    model, book: services.places.book, now: context.date + AppClock.offset, rest: rest),
                actions: actions)
        }
        .environment(\.weatherCredit, services.credit.credit)
        .environment(\.towns, services.towns)
        .modifier(DeviceColors())
        .onChange(of: Sight(attention: window.attention, wakes: window.wakes), initial: true) { _, sight in
            model.attention = sight.attention
        }
        .onChange(of: services.location.openings) { model.locationIsOpen(isAllowed: DeviceLocation.isAllowed) }
        .onDisappear { model.end() }
        #if DEBUG
        .modifier(RoadAsked(model: model, towns: services.towns, actions: actions))
        #endif
    }
}

/// Up over the window and down again. Only the picture moves: the page keeps the safe area of the place where it will
/// stand.
private struct RisesFromBelow: Transition {
    let way: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        content.modifier(Lowered(way: phase.isIdentity ? 0 : way).ignoredByLayout())
    }
}

private struct Lowered: GeometryEffect {
    var way: CGFloat

    var animatableData: CGFloat {
        get { way }
        set { way = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 0, y: way))
    }
}
