import SwiftUI
import WeatherFrogKit

/// Shows the page of a phone-sized window. Between the places and the page of one of them the strip grows to the
/// whole screen, or shrinks back, and the frog travels along. From and to the start page only he does. Every other
/// change has no movement of its own.
struct PageTurn<Page: View>: View {
    let page: PhonePage
    let window: WindowState
    let look: PhoneLook
    @ViewBuilder let show: (PhonePage) -> Page

    /// The page before, until the new one is in its place. Kept beside it, so that neither is built anew.
    @State private var settled: PhonePage
    /// The page asked for last. What ends a turn began with an older one.
    @State private var latest: PhonePage
    @State private var flight: PlaceFlight?
    /// The sky of the page that shrinks into its strip. That page is gone before its sky has arrived.
    @State private var leaving: SkyStand?
    /// From 0 to 1 while a flight lasts, or while one page fades into the other.
    @State private var time: CGFloat = 0
    @State private var cover = 1.0
    @State private var generation = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction

    init(page: PhonePage, window: WindowState, look: PhoneLook, @ViewBuilder show: @escaping (PhonePage) -> Page) {
        self.page = page
        self.window = window
        self.look = look
        self.show = show
        _settled = State(initialValue: page)
        _latest = State(initialValue: page)
    }

    var body: some View {
        GeometryReader { space in
            let insets = space.safeAreaInsets
            let sides = PageSides(insets)
            let size = CGSize(
                width: space.size.width + sides.width, height: space.size.height + insets.top + insets.bottom)
            ZStack {
                if page != .places || settled != .places {
                    layer(isNew: page != .places) { show(page == .places ? settled : page) }
                }
                if page == .places || settled == .places {
                    layer(isNew: page == .places) { show(.places) }
                }
            }
            .safeAreaPadding(.top, max(0, Stage.leastTop - insets.top))
            .frame(width: space.size.width, height: space.size.height)
            .overlay(alignment: .top) {
                if let flight {
                    FlightLayer(time: time, flight: flight, leaving: leaving, window: window, look: look)
                        // As one picture, or the sky would show through the frog.
                        .compositingGroup()
                        .opacity(cover)
                        .frame(width: size.width, height: size.height)
                        .padding(sides.outward)
                        .ignoresSafeArea(edges: .vertical)
                }
            }
            .onChange(of: page) { old, new in
                latest = new
                // Without weather, or with it: a turn under way goes on to the page that has come in the meantime.
                if (old == .places) != (new == .places) {
                    turn(to: new, size: size, sides: direction == .rightToLeft ? sides.mirrored : sides)
                } else if !window.isTurning {
                    settled = new
                }
            }
        }
        .onDisappear { if window.isTurning { land() } }
    }

    private func layer(isNew: Bool, @ViewBuilder content: () -> Page) -> some View {
        content()
            .modifier(TurnOpacity(
                time: time, isNew: isNew, isAlone: (page == .places) == (settled == .places),
                flight: flight))
            .zIndex(isNew ? 1 : 0)
            // Only one of the two is there for VoiceOver.
            .accessibilityHidden(true, isEnabled: !isNew)
    }

    private func turn(to new: PhonePage, size: CGSize, sides: PageSides) {
        // Back before it had arrived, or behind a sheet that has the frog.
        guard !window.isTurning, !window.isFrogOnSheet else { return land() }
        generation += 1
        let generation = generation
        window.isTurning = true
        window.opensWithoutWeather = new == .noWeather
        time = 0
        cover = 1
        let flies = !reduceMotion
        if flies {
            let way: PlaceFlight.Way = new == .places ? .closes : .opens
            let strip = window.strip?.frame
            let start = window.lastFrog?.stand ?? FrogStand(
                x: size.width - sides.trailing - SheetMotion.frogWidth - 12, rim: strip?.minY ?? 0,
                width: SheetMotion.frogWidth)
            flight = PlaceFlight(way: way, size: size, sides: sides, start: start, strip: strip)
            leaving = way == .closes ? window.departure?.look.air : nil
            window.isFrogOnSheet = true
        }
        // Not before the new page is laid out, so that the frog knows where he goes.
        Task {
            guard generation == self.generation else { return }
            run(generation, flies: flies)
        }
    }

    private func run(_ generation: Int, flies: Bool) {
        let arrival = flies ? PlaceFlight.arrival : 1
        let duration = flies ? PlaceFlight.duration : 0.25
        withAnimation(.linear(duration: duration * arrival), completionCriteria: .logicallyComplete) {
            time = arrival
        } completion: {
            guard generation == self.generation else { return }
            guard flies else { return land() }
            // The new page lies under the flight, line for line. Only its words come out now.
            window.isFrogOnSheet = false
            settled = latest
            withAnimation(.linear(duration: duration * (1 - arrival))) { time = 1 }
            withAnimation(.easeInOut(duration: 0.2), completionCriteria: .logicallyComplete) {
                cover = 0
            } completion: {
                if generation == self.generation { land() }
            }
        }
    }

    private func land() {
        generation += 1
        if flight != nil { window.isFrogOnSheet = false }
        (flight, leaving) = (nil, nil)
        settled = latest
        // Where the next turn begins. Until then only the settled page is there.
        time = 0
        (window.isTurning, window.opensWithoutWeather) = (false, false)
    }
}

/// When a page can be seen during a turn.
private struct TurnOpacity: ViewModifier, Animatable {
    var time: CGFloat
    let isNew: Bool
    let isAlone: Bool
    let flight: PlaceFlight?

    nonisolated var animatableData: CGFloat {
        get { time }
        set { time = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(opacity)
    }

    private var opacity: Double {
        if isAlone { return 1 }
        // The page before stays under the one that fades in.
        guard let flight else { return isNew ? time : 1 }
        return flight.showsNew(at: time) == isNew ? 1 : 0
    }
}

/// The sky, the sheet and the frog on their way.
private struct FlightLayer: View, Animatable {
    var time: CGFloat
    let flight: PlaceFlight
    let leaving: SkyStand?
    let window: WindowState
    let look: PhoneLook

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    nonisolated var animatableData: CGFloat {
        get { time }
        set { time = newValue }
    }

    var body: some View {
        let picture = way.picture(at: time, end: end)
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                sky(picture)
                    .frame(width: picture.sky.width, height: picture.sky.height)
                    .clipShape(.rect(
                        topLeadingRadius: picture.skyCorner, topTrailingRadius: picture.skyCorner, style: .circular))
                    .mask {
                        VStack(spacing: 0) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: PlaceFlight.fade)
                        }
                    }
                    .offset(x: picture.sky.minX, y: picture.sky.minY)
                    .opacity(picture.skyOpacity)
                SheetPaper(
                    size: CGSize(width: flight.size.width - flight.sides.width, height: flight.size.height + 200),
                    palette: look.palette
                ) {
                    EdgeFrogShadow(isAwake: look.mood != .asleep, size: frogSize(picture.frog), palette: look.palette)
                        .offset(
                            x: picture.frog.x - flight.sides.leading + 9 * scale(picture.frog),
                            y: 10 * scale(picture.frog) - chin(picture.frog))
                }
                .offset(x: flight.sides.leading, y: picture.frog.rim)
                .opacity(picture.paperOpacity)
            }
            .compositingGroup()
            .opacity(picture.cover)
            // Drawn at one size, so that his picture is made only once.
            LivingFrog(mood: look.mood, size: Self.frog)
                .scaleEffect(scale(picture.frog), anchor: .topLeading)
                .offset(x: picture.frog.x, y: picture.frog.rim - chin(picture.frog))
        }
        .frame(width: flight.size.width, height: flight.size.height, alignment: .topLeading)
        .clipped()
        // Its places are measured from the left.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The list tells where its strip is only once it is laid out.
    private var way: PlaceFlight {
        guard flight.way == .closes else { return flight }
        return PlaceFlight(
            way: .closes, size: flight.size, sides: flight.sides, start: flight.start, strip: window.strip?.frame)
    }

    /// That of the page, moved from where the strip shows it. A page that comes tells of it once it is laid out;
    /// without weather there are only the colours.
    @ViewBuilder private func sky(_ picture: PlaceFlight.Picture) -> some View {
        if let stand = leaving ?? (flight.way == .opens ? window.departure?.look.air : nil) {
            let aside = window.strip?.aside ?? .zero
            let slit = SmallSky.slit(
                stand.weather, rim: stand.room.rim, height: window.strip?.frame.height ?? 0, aside: aside.dy)
            FlightAir(stand: stand, isDark: colorScheme == .dark, isCalm: contrast == .increased)
                .equatable()
                .offset(
                    x: -SmallSky.mostAside - picture.sky.minX - picture.slit * aside.dx,
                    y: -picture.slit * slit)
                .frame(width: picture.sky.width, height: picture.sky.height, alignment: .topLeading)
        } else {
            SkyView(
                fields: window.strip?.sky.map { Palette($0.backdrop, isDark: colorScheme == .dark).sky }
                    ?? look.palette.sky,
                ratio: picture.sky.height / max(1, picture.skyUnit))
        }
    }

    /// Where the frog of the new page sits. It tells once it is laid out.
    private var end: FrogStand {
        window.nextFrog ?? flight.start
    }

    private static let frog = CGSize(
        width: SheetMotion.frogWidth,
        height: SheetMotion.frogWidth * Stage.frogPicture.height / Stage.frogPicture.width)

    private func scale(_ stand: FrogStand) -> CGFloat { stand.width / Self.frog.width }

    private func frogSize(_ stand: FrogStand) -> CGSize {
        CGSize(width: Self.frog.width * scale(stand), height: Self.frog.height * scale(stand))
    }

    private func chin(_ stand: FrogStand) -> CGFloat {
        stand.width * Stage.frogChin / Stage.frogPicture.width
    }
}
