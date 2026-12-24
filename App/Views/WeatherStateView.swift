import SwiftUI

struct WeatherStateView: View {
    let model: WeatherModel

    var body: some View {
        switch model.state {
        case .loading:
            ProgressView("Loading the weather…")
                .padding()
        case .failed(let error):
            AsleepView(error: error) { model.tryAgain() }
        case .forecast(let forecast):
            ForecastView(forecast: forecast, timeZone: model.place.timeZone, credit: model.credit)
        }
    }
}
