import SwiftUI
import WeatherFrogKit

struct WeatherStateView: View {
    let weather: WeatherModel
    let credit: CreditModel

    var body: some View {
        switch weather.state {
        case .noPlace:
            EmptyView()
        case .loading(let isSlow):
            LoadingView(isSlow: isSlow) { weather.tryAgain() }
        case .failed(let error):
            FrogView(isAwake: false)
            AsleepView(error: error) { weather.tryAgain() }
        case .forecast(let forecast):
            if let place = weather.place {
                let timeZone = place.timeZone(startOfDay: forecast.days?.value.first?.date)
                FrogView(isAwake: true)
                // Hours that are over go when the hour turns, with or without a new answer.
                TimelineView(QuarterHours()) { context in
                    ForecastView(
                        forecast: forecast, timeZone: timeZone, now: context.date,
                        warningsCheckedAt: weather.warningsCheckedAt, credit: credit.credit)
                }
            }
        }
    }
}
