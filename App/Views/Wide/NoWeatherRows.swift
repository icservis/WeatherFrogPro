import SwiftUI
import WeatherFrogKit

/// While there is no weather: why, and what can be done. At the left margin, under the words on the sky.
struct NoWeatherRows: View {
    let weather: WeatherModel
    let window: WindowState
    let search: LocationModel?
    let palette: Palette

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let search {
                LocationPrompt(location: search, alignment: .leading)
                Button("Find a town", systemImage: "magnifyingglass") { window.isFinding = true }
            } else {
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
                    AsleepView(error: error, alignment: .leading) { weather.tryAgain() }
                case .noPlace, .forecast:
                    EmptyView()
                }
            }
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(Color(palette.ink))
        .frame(maxWidth: .infinity, alignment: .leading)
        // Clear of the frog's hands.
        .padding(.top, 62)
        .padding(.bottom, 126)
    }
}
