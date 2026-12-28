import SwiftUI

extension Arrival {
    /// The first layout of a page takes longer than a picture, and would swallow the beginning of the way. For as
    /// long as a short rest takes much longer than it should it is still going on, and what it puts in its place
    /// would come along on the way.
    @MainActor
    static func isLaidOut() async {
        for _ in 0..<5 {
            let rest = await ContinuousClock().measure { try? await Task.sleep(for: .milliseconds(50)) }
            if rest < .milliseconds(80) { return }
        }
    }
}

extension Animation {
    /// The way of the rim from one page to the next, as a raised sheet comes up.
    static let arrives = Animation.timingCurve(0.35, 0.1, 0.4, 1, duration: 0.56)
    /// What the old page leaves goes before the rim is far from where it was.
    static let departs = Animation.easeOut(duration: 0.3)
    /// What is said in the place of other words waits until these are gone, and is there with the rim.
    static let tells = Animation.easeOut(duration: 0.26).delay(0.3)
}

extension AnyTransition {
    /// One sentence or sign after the other in the same place, never both at once.
    static var tellsNext: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeInOut(duration: 0.25).delay(0.25)),
            removal: .opacity.animation(.easeInOut(duration: 0.25)))
    }
}

extension View {
    /// Only the fading has its own time. Where the view stands goes with the rim.
    func departing(_ isGone: Bool) -> some View {
        animation(.departs) { $0.opacity(isGone ? 0 : 1) }
    }

    /// Leaves word of how this page looks, for as long as it is on the screen. `nil` when no page should begin
    /// where this one stands.
    /// - Parameter sky: what is over the page now, for the buttons at its foot.
    func departs(_ window: WindowState, as look: Departure?, under sky: PageSky) -> some View {
        modifier(Departs(window: window, look: look, sky: sky))
    }
}

private struct Departs: ViewModifier {
    let window: WindowState
    let look: Departure?
    let sky: PageSky

    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onChange(of: look, initial: true) {
                window.departure = look.map { (id, $0) }
                if let sky = look?.sky, sky != .off { window.lastSky = sky }
            }
            .onChange(of: sky, initial: true) { (window.pageSky, window.skyPlace) = (sky, nil) }
            // Not that of the page that came in its place.
            .onDisappear { if window.departure?.page == id { window.departure = nil } }
    }
}

/// What the page before leaves behind the sheet: its sky, its sign and its words.
struct DepartingSky: View {
    let arrival: Arrival
    /// It is still what is to be seen, and to be read.
    let isHeld: Bool
    let stage: Stage

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let palette = arrival.from.sky
            .palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
        ZStack(alignment: .topLeading) {
            if let air = arrival.from.air {
                let sky = AirSky(air.weather, in: air.room, isDark: palette.isDark)
                StageSky(fields: sky.fields, stage: stage)
                HeldAir(sky: sky, stand: air, isCalm: contrast == .increased)
                    .coversSky(stage, composedFor: air.room.size)
            } else {
                StageSky(fields: palette.sky, stage: stage)
            }
            if let words = arrival.words {
                SceneHeader(words: words, stage: stage, palette: palette)
            }
            if let sign = arrival.sign {
                SceneSignView(stand: sign, stage: stage, palette: palette, isResting: false)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true, isEnabled: !isHeld)
    }
}

/// The colour of the sheet before, over the new one.
struct DepartingSheet: View {
    let arrival: Arrival
    let stage: Stage

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let motion = Motion(stage: stage)
        SheetView(
            stage: stage,
            palette: arrival.from.sky
                .palette(isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased),
            isFrogAwake: arrival.sign?.sign != .asleep)
            .follows { motion.sheet($0) }
        if arrival.from.air?.weather.fall == .snow {
            LyingSnow()
                .frame(width: stage.size.width)
                .follows { Pose(y: motion.rim($0) - LyingSnow.edge) }
        }
    }
}
