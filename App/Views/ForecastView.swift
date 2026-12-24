import SwiftUI
import WeatherFrogKit

/// The parts of a forecast that are still valid. An expired part is simply absent.
struct ForecastView: View {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    let warningsCheckedAt: Date?
    let credit: CreditModel.Credit

    var body: some View {
        VStack(spacing: 16) {
            if let current = forecast.current {
                CurrentSection(current: current.value)
            }
            WeatherCreditView(credit: credit)
            if let hours = forecast.hours {
                HoursSection(hours: hours.value, timeZone: timeZone, now: now)
            }
            if let days = forecast.days {
                DaysSection(days: days.value, hours: forecast.hours?.value ?? [], timeZone: timeZone, now: now)
            }
            if let warnings = forecast.warnings {
                WarningsSection(report: warnings.value)
            } else if let warningsCheckedAt {
                OldWarningsSection(checkedAt: warningsCheckedAt, timeZone: timeZone)
            }
            DataCheckSection(forecast: forecast, timeZone: timeZone)
        }
    }
}
