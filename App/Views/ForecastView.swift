import SwiftUI
import WeatherFrogKit

/// The parts of a forecast that are still valid. An expired part is simply absent.
struct ForecastView: View {
    let forecast: Forecast
    let timeZone: TimeZone
    let credit: WeatherModel.Credit

    var body: some View {
        VStack(spacing: 16) {
            if let current = forecast.current {
                CurrentSection(current: current.value)
            }
            WeatherCreditView(credit: credit)
            if let hours = forecast.hours {
                HoursSection(hours: hours.value, timeZone: timeZone)
            }
            if let days = forecast.days {
                DaysSection(days: days.value, hours: forecast.hours?.value ?? [], timeZone: timeZone)
            }
            if let warnings = forecast.warnings {
                WarningsSection(report: warnings.value)
            }
            DataCheckSection(forecast: forecast, timeZone: timeZone)
        }
    }
}
