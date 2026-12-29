import SwiftUI
import WeatherFrogKit

/// Follows what a wide page tells: ends the first moment of a place, remembers how the page stood, and says what the
/// phone's pages say to VoiceOver.
struct WideScenes: ViewModifier {
    /// `nil` with weather.
    let scene: PageScene?
    let rest: WideHold.Rest
    let hold: WideHold
    let weather: WeatherModel
    let window: WindowState
    let moment: Moment?
    let format: WeatherFormat

    /// A sign was the last thing that was told.
    @State private var hadSign = false

    func body(content: Content) -> some View {
        let sentence = scene?.sentence.map { String(localized: $0) }
        content
            .task(id: Stay(place: weather.place?.id, hasWeather: scene == nil)) {
                await hold.follow(weather.place?.id, hasWeather: scene == nil)
            }
            .onChange(of: rest, initial: true) {
                guard scene?.isQuiet != true else { return }
                hold.rest = rest
                if rest.sky != .off { window.lastSky = rest.sky }
            }
            // Before the words of the new page are measured, or the rim would not go with the rest.
            .onChange(of: Told(turn: scene?.turn, hasWeather: scene == nil)) { hold.turn() }
            .onChange(of: sentence, initial: true) { old, new in
                window.pageTells(new)
                guard let new else { return }
                hadSign = true
                // The first sentence of the start is read with the page. What comes of a tap is news.
                if case .find = scene?.way, old == new { return }
                if !window.isShowingRoad { Spoken.announce(new) }
            }
            .onChange(of: scene == nil) {
                guard let moment, hadSign else { return }
                hadSign = false
                if !window.isShowingRoad { Spoken.announce(moment.spokenArrival(format)) }
            }
            .onChange(of: weather.trouble) { _, trouble in
                if let trouble, !window.isShowingRoad { Spoken.announce(String(localized: trouble.sentence)) }
            }
    }

    private struct Stay: Hashable {
        let place: Place.ID?
        let hasWeather: Bool
    }

    private struct Told: Hashable {
        let turn: PageScene.Turn?
        let hasWeather: Bool
    }
}

extension AnyTransition {
    /// Numbers fade in, but go at once: none outlives its forecast.
    static var numbers: AnyTransition { .asymmetric(insertion: .opacity, removal: .identity) }
}

extension View {
    /// Where a view stands. With less motion it is there at once, while its colours still fade.
    func stands(x: CGFloat = 0, y: CGFloat, isStill: Bool) -> some View {
        modifier(Stands(place: CGSize(width: x, height: y), isStill: isStill))
    }
}

private struct Stands: ViewModifier {
    let place: CGSize
    let isStill: Bool

    @Environment(\.weatherFade) private var fade
    @Environment(\.displayScale) private var scale

    func body(content: Content) -> some View {
        content.transaction {
            if isStill {
                $0.animation = nil
            } else if let glide = fade.glide {
                $0.animation = glide
            }
        } body: {
            $0.modifier(Shift(place: onPixels))
        }
    }

    /// `offset` ends on whole pixels by itself. Between them text would be soft.
    private var onPixels: CGSize {
        CGSize(width: (place.width * scale).rounded() / scale, height: (place.height * scale).rounded() / scale)
    }
}

/// `offset` goes with the page's own animation whatever is asked for it alone. An effect of its own does as it is told.
private struct Shift: GeometryEffect {
    var place: CGSize

    var animatableData: CGSize.AnimatableData {
        get { place.animatableData }
        set { place.animatableData = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: place.width, y: place.height))
    }
}
