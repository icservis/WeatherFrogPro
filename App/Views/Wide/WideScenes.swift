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
                Spoken.announce(new)
            }
            .onChange(of: scene == nil) {
                guard let moment, hadSign else { return }
                hadSign = false
                Spoken.announce(moment.spokenArrival(format))
            }
            .onChange(of: weather.trouble) { _, trouble in
                if let trouble { Spoken.announce(String(localized: trouble.sentence)) }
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
        transaction { if isStill { $0.animation = nil } } body: { $0.offset(x: x, y: y) }
    }
}
