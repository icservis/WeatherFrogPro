import SwiftUI
import WeatherFrogKit

/// The page "Weather on the road" in a window of any size: the map behind everything, the head, and the sheet with the
/// frog, over the foot of the map or beside the road. `RoadStage` knows which, so a phone that is turned keeps it all.
struct RoadPhonePage: View {
    let state: RoadPageState
    let actions: RoadActions
    let credit: CreditModel.Credit
    /// For the search. `nil` when the list could not be read.
    let towns: TownList?
    let window: RoadStage

    /// Where the sheet rests, and how far it is pulled up, which is between 0 and 1 only under a finger.
    @State private var rest: RoadStage.Rest
    @State private var opening: RoadOpening
    @State private var grip: Grip?
    /// The road whose weather has been told, once for each.
    @State private var told: Road?
    /// The field that takes words.
    @State private var typing: RoadPageState.End?
    /// How high what lies on the sheet is, and how large the words of the capsule are.
    @State private var content: CGFloat = RoadStage.usualContent
    @State private var startContent: CGFloat = RoadStage.usualStart
    @State private var capsuleWords = CGSize.zero
    @State private var isShowingWarnings = false
    /// When the cross last led back and not away.
    @State private var turned: ContinuousClock.Instant?
    /// With less motion the sheet goes out here and comes in there. 1 all the rest of the time.
    @State private var strength = 1.0
    /// Where it is going meanwhile.
    @State private var goal: RoadStage.Rest?
    /// Only of this page: it keeps the frog while the warnings rise over the sheet.
    @State private var frogs = WindowState()
    @Environment(\.weatherFormat) private var format
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(state: RoadPageState, actions: RoadActions, credit: CreditModel.Credit, towns: TownList?, window: RoadStage) {
        (self.state, self.actions, self.credit, self.towns, self.window) = (state, actions, credit, towns, window)
        _rest = State(initialValue: state.rest)
        _opening = State(initialValue: state.rest == .up ? .up : .low)
        _typing = State(initialValue: state.field)
        _told = State(initialValue: state.answeredRoad)
        #if SAMPLE_WEATHER
        // `-roadWarnings YES`, for a picture of all warnings.
        _isShowingWarnings = State(initialValue: UserDefaults.standard.bool(forKey: "roadWarnings"))
        #endif
    }

    var body: some View {
        let stage = stage
        let palette = Palette.road(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        ZStack(alignment: .topLeading) {
            map(stage, palette)
            RoadHead(
                state: state, content: state.content(at: rest), wayOut: wayOut, stage: stage, palette: palette,
                actions: actions, leave: leave, measured: { capsuleWords = $0 })
                .accessibilitySortPriority(3)
            RoadMoving(edge: edge(stage), opening: opening) { edge, opening in
                RoadPaper(stage: stage, palette: palette, edge: edge, window: frogs) {
                    // In one stack, or each would have a sheet and a frog of its own while one goes and another comes.
                    ZStack(alignment: .top) { sheet(stage, palette, opening) }
                        // The road may also be found, or lost, while the sheet rests.
                        .animation(.easeOut(duration: 0.25), value: state.content(at: rest))
                }
            }
            // Without the line of a drive the sheet is lower, where it would else be always there.
            .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: stage.hasLine)
            .opacity(strength)
            .accessibilitySortPriority(2)
        }
        .frame(width: stage.size.width, height: stage.size.height, alignment: .topLeading)
        // The warnings rise over the sheet and are as wide. The rest of the window counts as kept by the system there.
        .padding(.leading, -stage.besideSheet.leading)
        .padding(.trailing, -stage.besideSheet.trailing)
        .modifier(RoadWarningsSheet(
            drive: state.content(at: rest) == .drive ? state.drive : nil, credit: credit, palette: palette,
            window: frogs, isShown: $isShowingWarnings))
        .safeAreaPadding(.leading, stage.besideSheet.leading)
        .safeAreaPadding(.trailing, stage.besideSheet.trailing)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, leave)
        .onChange(of: state.rest) { go(to: state.rest) }
        .onChange(of: typing) { go(to: state.rest(typing: typing)) }
        .onChange(of: state.answeredRoad) { tell() }
    }

    private var stage: RoadStage {
        var stage = window
        (stage.content, stage.startContent, stage.capsuleWords) = (content, startContent, capsuleWords)
        stage.hasLine = stage.folds || state.content(at: rest) == .drive
        return stage
    }

    private func edge(_ stage: RoadStage) -> CGFloat {
        switch state.stand(at: rest) {
        case .start: stage.edge(.start)
        case .typing: stage.edge(.typing)
        case .low, .up: stage.edge(open: opening.open)
        }
    }

    // MARK: Its parts

    @ViewBuilder private func map(_ stage: RoadStage, _ palette: Palette) -> some View {
        let rest = state.stand(at: rest)
        #if SAMPLE_WEATHER
        if RoadGround.isOn {
            RoadGround(state: state, rest: rest, stage: stage, palette: palette)
        } else {
            RoadMap(state: state, rest: rest, stage: stage, palette: palette, actions: actions)
        }
        #else
        RoadMap(state: state, rest: rest, stage: stage, palette: palette, actions: actions)
        #endif
    }

    @ViewBuilder private func sheet(_ stage: RoadStage, _ palette: Palette, _ opening: RoadOpening) -> some View {
        switch state.content(at: rest) {
        case .ends:
            RoadStart(
                state: state, stage: stage, palette: palette, towns: towns, typing: $typing, actions: actions,
                measured: { height in grow { startContent = height } })
        case .search:
            RoadTrouble(
                state: state, stage: stage, palette: palette, typing: $typing, actions: actions,
                measured: { height in grow { content = height } })
        case .drive:
            if let drive = state.drive {
                RoadSheet(
                    drive: drive, now: state.now, stage: stage, opening: opening, credit: credit, palette: palette,
                    actions: actions, pull: pull(stage), measured: { height in grow { content = height } })
                    .environment(\.showsRoadWarnings, $isShowingWarnings)
                    // The road leaves the map at once, and its times never stand without it.
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    .onDisappear { grip = nil }
            }
        }
    }

    private var wayOut: RoadWayOut {
        state.wayOut(at: rest, isCovered: typing != nil || isShowingWarnings)
    }

    /// The cross and Escape.
    private func leave() {
        // A second tap means what the first one did, and not what the cross has become under the finger.
        let now = ContinuousClock.now
        if wayOut != .close { turned = now } else if let turned, now - turned < .milliseconds(400) { return }
        actions.leave(wayOut) { (typing, isShowingWarnings) = (nil, false) }
    }

    /// The weather has come, or there is none. Nobody who cannot see the page would notice it.
    private func tell() {
        guard let road = state.answeredRoad, road != told, let drive = state.drive else { return }
        told = road
        Spoken.announce(RoadReport(drive).spoken(format))
    }

    // MARK: How it moves

    private enum Grip {
        /// How far the sheet was open when the finger came down.
        case holds(CGFloat)
        /// The page was sent elsewhere meanwhile. The finger means nothing until it comes down again.
        case lost
    }

    private func go(to next: RoadStage.Rest) {
        if grip != nil { grip = .lost }
        guard reduceMotion else {
            return withAnimation(.smooth(duration: 0.4)) { stand(at: next) }
        }
        guard next != goal ?? rest || opening != (next == .up ? .up : .low) else { return }
        goal = next
        // Not down to nothing, or VoiceOver would lose its place on the sheet.
        withAnimation(.easeOut(duration: 0.14), completionCriteria: .logicallyComplete) {
            strength = 0.01
        } completion: {
            // Sent on somewhere else by then, it is there already.
            guard let goal else { return }
            self.goal = nil
            stand(at: goal)
            withAnimation(.easeIn(duration: 0.22)) { strength = 1 }
        }
    }

    private func stand(at next: RoadStage.Rest) {
        rest = next
        opening = next == .up ? .up : .low
    }

    /// What lies on the sheet has got another height, as with a longer sentence.
    private func grow(_ change: () -> Void) {
        withAnimation(reduceMotion || grip != nil ? nil : .smooth(duration: 0.3), change)
    }

    private func pull(_ stage: RoadStage) -> RoadPull {
        RoadPull { points, seen in
            guard isPulled else { return }
            switch grip {
            case .lost: break
            case .holds(let start): opening.open = stage.open(from: start, moved: points)
            case nil:
                // Caught on its way, it stands under the finger. Only an animation ends the one that is running.
                grip = .holds(seen.open)
                withAnimation(.linear(duration: 0)) {
                    opening = RoadOpening(open: stage.open(from: seen.open, moved: points), rest: seen.rest)
                }
            }
        } ended: { speed in
            guard isPulled, case .holds = grip else { return grip = nil }
            grip = nil
            go(to: stage.rest(open: opening.open, speed: speed))
        } toggle: {
            if isPulled { go(to: rest == .up ? .low : .up) }
        }
    }

    /// Only the sheet of a drive follows a finger.
    private var isPulled: Bool {
        let rest = goal ?? rest
        return (rest == .low || rest == .up) && state.content(at: rest) == .drive
    }
}
