import SwiftUI
import WeatherFrogKit

/// What stands there while there is no forecast.
struct WeatherStateView: View {
    let weather: WeatherModel

    var body: some View {
        switch weather.state {
        case .noPlace:
            EmptyView()
        case .loading(let isSlow):
            LoadingView(isSlow: isSlow) { weather.tryAgain() }
        case .failed(let error):
            FrogView(isAwake: false)
            AsleepView(error: error) { weather.tryAgain() }
        case .forecast:
            // `ForecastScreen` shows this one.
            EmptyView()
        }
    }
}
