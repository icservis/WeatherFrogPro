import SwiftUI
import WeatherFrogKit

/// The smaller numbers under the large one.
struct NowDetails: View {
    let headline: Headline

    @Environment(\.weatherFormat) private var format

    var body: some View {
        Text(
            "Feels like \(format.temperature(headline.feelsLike)), wind \(format.windSpeed(headline.wind.speed))",
            comment: "A temperature and a wind speed with its unit.")
        Text("Pressure \(format.pressure(headline.pressure))", comment: "Air pressure with its unit.")
    }
}
