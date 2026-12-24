import SwiftUI
import WeatherFrogKit

/// The weather of the window's place.
struct WeatherDetail: View {
    let weather: WeatherModel
    let credit: CreditModel

    var body: some View {
        DetailContent(weather: weather, credit: credit)
            .foregroundStyle(Color(.ink))
            .background(Color(.page))
            #if SAMPLE_WEATHER
            .safeAreaInset(edge: .top, spacing: 0) { SampleBanner() }
            #endif
            .navigationTitle(weather.place.map(PlaceText.name) ?? "WeatherFrog")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}

/// The forecast, or what stands there while there is none.
private struct DetailContent: View {
    let weather: WeatherModel
    let credit: CreditModel

    var body: some View {
        if case .forecast(let forecast) = weather.state, let place = weather.place {
            ForecastScreen(forecast: forecast, place: place, weather: weather, credit: credit.credit)
                // Another place starts on today.
                .id(place.id)
        } else {
            ScrollView {
                VStack(spacing: 16) {
                    WeatherStateView(weather: weather)
                }
                .padding()
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .refreshable { await weather.refresh() }
        }
    }
}
