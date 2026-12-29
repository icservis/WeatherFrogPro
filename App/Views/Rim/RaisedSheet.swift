import SwiftUI
import WeatherFrogKit

/// The colours and the frog that a phone's page and a sheet over it have in common.
struct PhoneLook: Hashable {
    var palette: Palette
    var mood: FrogMood
}

extension View {
    /// Raises a sheet over a phone's page, with the frog on its edge. What lies on it is a `RaisedPage`.
    ///
    /// Not a presentation of the system: that one has its own times, its own shade and no place for a frog who
    /// sits on the edge and comes along from the page below.
    /// - Parameters:
    ///   - isElsewhere: for now a sheet of the system shows the same page. This one comes back where it was.
    ///   - rim: the sheet's upper edge, from the top of the window.
    func raisedSheet(
        isPresented: Bool, isElsewhere: Bool = false, rim: CGFloat = SheetMotion.usualRim, look: PhoneLook,
        window: WindowState, sounds: FrogSounds, close: @escaping () -> Void,
        @ViewBuilder page: @escaping () -> some View
    ) -> some View {
        modifier(RaisedSheet(
            isPresented: isPresented && !isElsewhere, isElsewhere: isElsewhere, rim: rim, look: look, window: window,
            sounds: sounds, close: close, page: page))
    }

    /// For the frog of a phone's page: tells a raised sheet where he is, and is gone while it has him.
    func pageFrog(_ window: WindowState) -> some View {
        modifier(PageFrog(window: window))
    }
}

extension EnvironmentValues {
    /// How much of a raised sheet the keyboard covers. The page on it has got shorter by as much.
    @Entry var keyboardOnSheet: CGFloat = 0
    /// How far a raised sheet still is under its place, or has been pulled from it.
    @Entry var sheetDrop: CGFloat = 0
}

private struct PageFrog: ViewModifier {
    let window: WindowState

    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .opacity(window.isFrogOnSheet ? 0 : 1)
            .accessibilityHidden(true, isEnabled: window.isFrogOnSheet)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                let chin = Stage.frogChin / Stage.frogPicture.height
                // Scrolled away he is nowhere, and a sheet brings its own.
                window.setFrog(id, at: frame.maxY <= 0 ? nil : FrogStand(
                    x: frame.minX, rim: frame.minY + frame.height * chin, width: frame.width))
            }
            .onDisappear { window.setFrog(id, at: nil) }
    }
}

private struct RaisedSheet<Page: View>: ViewModifier {
    /// Whether it is asked for, and what decides how it comes and goes.
    private struct Wish: Equatable {
        let isPresented, isElsewhere: Bool
    }

    let isPresented: Bool
    let isElsewhere: Bool
    let rim: CGFloat
    let look: PhoneLook
    let window: WindowState
    let sounds: FrogSounds
    let close: () -> Void
    @ViewBuilder let page: () -> Page

    /// Longer than `isPresented`, until the sheet has gone down.
    @State private var isThere = false
    /// From 0, out of sight, to 1.
    @State private var rise: CGFloat = 0
    @State private var pulled: CGFloat = 0
    /// What the keyboard covered before the sheet began to go. The page keeps its height until it is gone.
    @State private var lastKeyboard: CGFloat = 0
    /// The sheet is as wide as the page.
    @State private var pageSides = PageSides()
    @State private var room = PullRoom()
    @State private var spoken = SpokenPlace()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction

    func body(content: Content) -> some View {
        content
            // Not `accessibilityHidden(isThere)`: a `false` out here would show what is hidden further in.
            .accessibilityHidden(true, isEnabled: isThere)
            .onGeometryChange(for: PageSides.self) { PageSides($0.safeAreaInsets) } action: { pageSides = $0 }
            .overlay {
                if isThere {
                    GeometryReader { space in
                        let insets = space.safeAreaInsets
                        // The chart of a phone on its side takes the whole width, and so does a sheet over it.
                        let sides = window.layout == .chart ? PageSides() : pageSides
                        let size = CGSize(
                            width: space.size.width - sides.width,
                            height: space.size.height + insets.top + insets.bottom)
                        let motion = SheetMotion(
                            size: size, rim: rim,
                            page: window.pageFrog?.stand.onPage(
                                size.width, beside: sides, isMirrored: direction == .rightToLeft))
                        RaisedLayer(
                            motion: motion, sides: sides, rise: rise, pulled: pulled,
                            // Not read when it goes: the keyboard may be told to leave before that.
                            keyboard: isPresented ? insets.bottom : lastKeyboard,
                            look: look, sounds: sounds, pull: pull(motion), close: close, page: page)
                            .environment(\.pullRoom, room)
                            .onChange(of: insets.bottom, initial: true) {
                                if isPresented { lastKeyboard = insets.bottom }
                            }
                            // In a cross-fade the page's frog comes back while the sheet still goes.
                            .onChange(
                                of: motion.hasFrog && (isPresented || !reduceMotion), initial: true
                            ) { _, isHere in
                                withAnimation(reduceMotion ? .falls : nil) { window.isFrogOnSheet = isHere }
                            }
                    }
                    // The keyboard may push what lies on the sheet, but never the sheet.
                    .ignoresSafeArea(.container)
                    // Not before the page is laid out. The first time that takes a moment, in which its words would run
                    // ahead of the sheet.
                    .task(id: isPresented) { if isPresented { withAnimation(.rises) { rise = 1 } } }
                }
            }
            .onChange(of: Wish(isPresented: isPresented, isElsewhere: isElsewhere), initial: true) { old, new in
                // A phone that was turned has its sheet back where it was.
                if new.isPresented, old == new || old.isElsewhere { rise = 1 }
                if new.isElsewhere, old.isPresented { return vanish() }
                isPresented ? open() : leave()
            }
            // The page goes with the sheet still on it when the window gets wide.
            .onDisappear { if isThere { window.isFrogOnSheet = false } }
    }

    private func open() {
        if isThere {
            withAnimation(.rises) { (rise, pulled) = (1, 0) }
        } else {
            spoken.remember()
            // What is under the sheet must not go on typing.
            putKeysAway()
            pulled = 0
            isThere = true
        }
    }

    private func leave() {
        guard isThere else { return }
        // Down with the sheet, not after it.
        putKeysAway()
        withAnimation(.falls, completionCriteria: .logicallyComplete) {
            rise = 0
        } completion: {
            // Asked for again on its way down.
            guard rise == 0 else { return }
            isThere = false
            window.isFrogOnSheet = false
            spoken.goBack()
        }
    }

    /// The page is on another sheet by now.
    private func vanish() {
        (isThere, rise) = (false, 0)
        window.isFrogOnSheet = false
    }

    private func pull(_ motion: SheetMotion) -> SheetPull {
        SheetPull(room: room, motion: motion) { points in
            if isPresented { pulled = points }
        } ended: { points, speed in
            guard isPresented else { return }
            if motion.closes(pulled: points, speed: speed) {
                close()
            } else {
                withAnimation(.smooth(duration: 0.3)) { pulled = 0 }
            }
        }
    }
}

extension Animation {
    fileprivate static let rises = Animation.timingCurve(0.35, 0.1, 0.4, 1, duration: 0.56)
    fileprivate static let falls = Animation.timingCurve(0.35, 0.1, 0.4, 1, duration: 0.42)
}

/// The shade, the sheet and the frog, all placed by how far the sheet has come up.
private struct RaisedLayer<Page: View>: View {
    let motion: SheetMotion
    let sides: PageSides
    let rise: CGFloat
    let pulled: CGFloat
    /// How much of the window it covers from below. The page ends over it, the sheet does not move.
    let keyboard: CGFloat
    let look: PhoneLook
    let sounds: FrogSounds
    let pull: SheetPull
    let close: () -> Void
    @ViewBuilder let page: () -> Page

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Without movement the sheet is in its place at once and fades in there.
        let height = reduceMotion ? 1 : rise
        ZStack(alignment: .topLeading) {
            Color(Palette.scrim)
                .opacity(Palette.scrimOpacity)
                .modifier(Carried(rise: height, pulled: pulled) { Pose(opacity: motion.shade($0, pulled: $1)) })
                .contentShape(.rect)
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
                .padding(sides.outward)
            sheet(height)
            if motion.hasFrog {
                LivingFrog(mood: look.mood, size: Self.frog, sounds: sounds)
                    .modifier(Carried(rise: height, pulled: pulled, pose: motion.frogPose))
            }
        }
        .frame(width: motion.size.width, height: motion.size.height, alignment: .topLeading)
        .padding(sides.inward)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        // Not before these: the first time, Close got the frame of the whole sheet.
        .opacity(reduceMotion ? rise : 1)
    }

    private static var frog: CGSize {
        CGSize(
            width: SheetMotion.frogWidth,
            height: SheetMotion.frogWidth * Stage.frogPicture.height / Stage.frogPicture.width)
    }

    private func sheet(_ height: CGFloat) -> some View {
        page()
            .environment(\.keyboardOnSheet, keyboard)
            .environment(\.sheetDrop, motion.top(height, pulled: pulled) - motion.rim)
            .frame(height: max(0, motion.size.height - motion.rim - keyboard), alignment: .topLeading)
            .ignoresSafeArea(.keyboard)
            .frame(width: motion.size.width, height: motion.size.height - motion.rim, alignment: .topLeading)
            .background(alignment: .top) {
                SheetPaper(size: CGSize(width: motion.size.width, height: motion.size.height), palette: look.palette) {
                    EmptyView()
                }
                .accessibilityHidden(true)
            }
            // On what lies there, such as a map, and not under it.
            .overlay(alignment: .topLeading) {
                if motion.hasFrog {
                    EdgeFrogShadow(isAwake: look.mood != .asleep, size: Self.frog, palette: look.palette)
                        .modifier(Carried(rise: height, pulled: pulled, pose: motion.shadowPose))
                        .allowsHitTesting(false)
                }
            }
            .clipShape(.rect(
                topLeadingRadius: Stage.corner, topTrailingRadius: Stage.corner, style: .circular))
            .contentShape(.rect)
            .pulls(pull)
            .foregroundStyle(Color(look.palette.ink))
            .tint(Color(look.palette.blue))
            // It rises in one piece. Without this every word on it goes its own way there, and those that are laid out
            // later than the rest run ahead of the sheet.
            .geometryGroup()
            .offset(y: motion.top(height, pulled: pulled))
    }
}

/// Whatever field is typed in lets go of the keys.
@MainActor func putKeysAway() {
    #if os(iOS)
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    #else
    NSApp.keyWindow?.makeFirstResponder(nil)
    #endif
}

/// What follows the sheet on another way than its own, and so has to be asked in every frame.
private struct Carried: ViewModifier, Animatable {
    var rise: CGFloat
    var pulled: CGFloat
    let pose: (_ rise: CGFloat, _ pulled: CGFloat) -> Pose

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(rise, pulled) }
        set { (rise, pulled) = (newValue.first, newValue.second) }
    }

    func body(content: Content) -> some View {
        let pose = pose(rise, pulled)
        content
            .scaleEffect(x: pose.scaleX, y: pose.scaleY, anchor: .topLeading)
            .offset(x: pose.x, y: pose.y)
            .opacity(pose.opacity)
    }
}

extension SheetMotion {
    /// His picture is as wide as he is on the sheet, and larger on the page below.
    fileprivate func frogPose(_ rise: CGFloat, _ pulled: CGFloat) -> Pose {
        let stand = frog(rise, pulled: pulled)
        let scale = stand.width / Self.frogWidth
        let chin = Stage.frogChin * Self.frogWidth / Stage.frogPicture.width
        return Pose(x: stand.x, y: stand.rim - chin * scale, scaleX: scale, scaleY: scale)
    }

    /// Measured from the edge of the sheet it falls on.
    fileprivate func shadowPose(_ rise: CGFloat, _ pulled: CGFloat) -> Pose {
        var pose = frogPose(rise, pulled)
        pose.x += 9 * pose.scaleX
        pose.y += 10 * pose.scaleY - top(rise, pulled: pulled)
        pose.opacity = hasShadow(rise, pulled: pulled) ? 1 : 0
        return pose
    }
}

/// What VoiceOver stood on before the sheet came, so that it can go back there.
@MainActor
final class SpokenPlace {
    #if os(iOS)
    private weak var element: AnyObject?

    func remember() {
        element = UIAccessibility.focusedElement(using: .notificationVoiceOver) as AnyObject?
    }

    func goBack() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        let element = element
        // Not before the page below can be reached again.
        Task { UIAccessibility.post(notification: .screenChanged, argument: element) }
    }
    #else
    func remember() {}
    func goBack() {}
    #endif
}
