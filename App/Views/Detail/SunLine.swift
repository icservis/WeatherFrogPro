import SwiftUI
import WeatherFrogKit

/// Sunrise and sunset of a day, or that the sun stays up or down.
struct SunLine: View {
    let day: DayForecast?
    let hours: [HourForecast]
    let timeZone: TimeZone

    var body: some View {
        if let day, let line = SunText(day: day, hours: hours, timeZone: timeZone).line {
            HStack(spacing: 8) {
                WeatherSymbol(name: "sun.horizon")
                    .accessibilityHidden(true)
                Text(line)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
        }
    }
}
