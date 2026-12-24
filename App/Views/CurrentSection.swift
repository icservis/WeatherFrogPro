import SwiftUI
import WeatherFrogKit

struct CurrentSection: View {
    let current: CurrentWeather

    var body: some View {
        Card(title: "Now") {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    symbol
                    summary
                }
                VStack(alignment: .leading, spacing: 8) {
                    symbol
                    summary
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Wind \(WeatherText.windSpeed(current.wind.speed))", comment: "The variable is a speed with its unit.")
                if let gust = current.wind.gust {
                    Text("Gusts \(WeatherText.windSpeed(gust))", comment: "Wind gusts. The variable is a speed with its unit.")
                }
                Text("Humidity \(WeatherText.percent(current.humidity))", comment: "The variable is a percentage.")
                Text("Pressure \(WeatherText.pressure(current.pressure))", comment: "Air pressure. The variable is a pressure with its unit.")
            }
        }
    }

    private var symbol: some View {
        WeatherSymbol(name: current.symbolName)
            .font(.largeTitle)
            .accessibilityHidden(true)
    }

    private var summary: some View {
        VStack(alignment: .leading) {
            Text(WeatherText.temperature(current.temperature))
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
            Text(current.condition.name)
                .font(.title3)
            Text("Feels like \(WeatherText.temperature(current.feelsLike))", comment: "The variable is a temperature.")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
