import SwiftUI
import WeatherFrogKit

/// The weather of the window's place.
struct WeatherDetail: View {
    let weather: WeatherModel
    let credit: CreditModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                WeatherStateView(weather: weather, credit: credit)
            }
            .padding()
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await weather.refresh() }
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
