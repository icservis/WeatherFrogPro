import SwiftUI
import WeatherFrogKit

/// A place without valid weather: that it is on its way, or why there is none.
struct NoWeatherPage: View {
    let weather: WeatherModel
    let window: WindowState
    let look: PhoneLook
    let sounds: FrogSounds

    var body: some View {
        WithoutWeather(
            name: weather.place.map(PlaceText.name) ?? "WeatherFrog", window: window, look: look, sounds: sounds
        ) {
            switch weather.state {
            case .loading(isSlow: false):
                Text("Loading the weather…")
            case .loading(isSlow: true):
                Text("The weather service is not answering. Check your internet connection.")
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { weather.tryAgain() }
                    .buttonStyle(.bordered)
            case .failed(let error):
                AsleepView(error: error) { weather.tryAgain() }
            case .noPlace, .forecast:
                EmptyView()
            }
        }
        .refreshable {
            sounds.play(.drip)
            await weather.refresh()
        }
    }
}
