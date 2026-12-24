import SwiftUI
import WeatherFrogKit

/// The coming hours as one chart: day and night, weather symbols, temperature, rain and wind.
/// It fills the height it is given.
struct MeteogramView: View {
    let forecast: Forecast
    let timeZone: TimeZone
    let now: Date
    /// Opens the readout at this time. For the gallery, which cannot point at the chart.
    var pinned: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.weatherFormat) private var format

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                if let meteogram = meteogram(width: geometry.size.width) {
                    MeteogramPlot(
                        meteogram: meteogram, timeZone: timeZone, size: geometry.size, pinned: pinned)
                        .id(hoursEdition)
                        .transition(.opacity)
                } else {
                    Text("No hourly forecast")
                        .foregroundStyle(Color(.softText))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .animation(reduceMotion ? nil : .default, value: hoursEdition)
        }
        // Larger text would leave no room for the curve.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        // Time runs from left to right in every language.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Changes only with new hourly numbers. The current weather is renewed far more often, and that
    /// must not fade the chart or close an open readout.
    private var hoursEdition: Date? { forecast.hours?.expires }

    private func meteogram(width: CGFloat) -> Meteogram? {
        Meteogram(
            hours: forecast.hours?.value ?? [], days: forecast.days?.value ?? [], timeZone: timeZone, now: now,
            unit: format.temperatureUnit, rainUnit: format.rainUnit, length: width < 430 ? 36 : width < 560 ? 48 : 72)
    }
}
