import SwiftUI
import WeatherFrogKit

/// The smaller numbers under the large one.
struct NowDetails: View {
    let headline: Headline

    @Environment(\.weatherFormat) private var format

    var body: some View {
        // Not broken between a speed and its unit.
        let wind = format.windSpeed(headline.wind.speed).replacing(" ", with: "\u{00A0}")
        Text(
            "Feels like \(format.temperature(headline.feelsLike)), wind \(wind)",
            comment: "A temperature and a wind speed with its unit.")
            // The units in words, which VoiceOver would otherwise spell or guess.
            .accessibilityLabel(Text(
                "Feels like \(format.spokenTemperature(headline.feelsLike)), wind \(format.spokenWindSpeed(headline.wind.speed))",
                comment: "A temperature and a wind speed with its unit."))
        Text("Pressure \(format.pressure(headline.pressure))", comment: "Air pressure with its unit.")
    }
}
