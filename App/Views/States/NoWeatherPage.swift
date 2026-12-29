import SwiftUI
import WeatherFrogKit

/// A place without valid weather: that it is on its way, or why there is none.
struct NoWeatherPage: View {
    let weather: WeatherModel
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds

    var body: some View {
        WaitingPage(weather: weather, window: window, look: look, sounds: sounds)
            // Another place begins with its own first moment.
            .id(weather.place?.id)
            .transition(.identity)
    }
}

/// The one way out of a failure.
struct RetryButton: View {
    let weather: WeatherModel
    let palette: Palette

    var body: some View {
        Button { weather.tryAgain() } label: {
            Label {
                Text("Try again")
            } icon: {
                Image(systemName: "arrow.clockwise").imageScale(.small)
            }
        }
        .buttonStyle(WideButtonStyle(palette: palette))
    }
}

private struct WaitingPage: View {
    let weather: WeatherModel
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds

    /// What is in the store is there long before this is over, and then no dots flash up.
    private let firstMoment: Duration

    @State private var isQuiet = true
    /// Until then the sky of the last weather stays, when that is no longer on the screen itself.
    @State private var quietSky: PageSky?

    init(weather: WeatherModel, window: WindowState, look: PhoneLook, sounds: FrogSounds) {
        self.weather = weather
        self.window = window
        self.look = look
        self.sounds = sounds
        // Where a forecast has run out its numbers are gone already. Only an answer that comes at once, such
        // as that there is no connection, is still waited for.
        let hasRunOut = weather.place != nil && window.departure?.look.place == weather.place?.id
        firstMoment = .milliseconds(hasRunOut ? 150 : 400)
        _quietSky = State(initialValue: window.departure == nil ? window.lastSky : nil)
    }

    var body: some View {
        let scene = WaitingScene(weather.state, isQuiet: isQuiet)
        let sentence = scene.map { String(localized: $0.sentence) }
        ScenePage(
            kind: .waiting, words: SceneWords(name: weather.place.map(PlaceText.name), sentence: sentence),
            sign: scene?.sign, sky: scene == nil ? quietSky ?? .off : .off, mood: look.mood,
            place: weather.place?.id, window: window, sounds: sounds, isWaiting: scene == nil, foot: 126
        ) {
            let offersRetry = scene?.offersRetry == true
            // Around the button, or nothing would be there to fade it in.
            VStack(spacing: 0) {
                if offersRetry {
                    RetryButton(weather: weather, palette: look.palette).transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: offersRetry)
        }
        .refreshable {
            sounds.play(.drip)
            await weather.refresh()
        }
        .task {
            try? await Task.sleep(for: firstMoment)
            isQuiet = false
        }
        .onChange(of: sentence, initial: true) {
            if let sentence, !window.isShowingRoad { Spoken.announce(sentence) }
        }
    }
}
