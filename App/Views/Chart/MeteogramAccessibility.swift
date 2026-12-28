import SwiftUI
import WeatherFrogKit

/// The chart in one sentence.
enum MeteogramSummary {
    /// A whole sentence for each kind of precipitation, so that a language can make its words agree.
    static func text(_ meteogram: Meteogram, timeZone: TimeZone, format: WeatherFormat) -> String {
        let hours = Int((meteogram.end.timeIntervalSince(meteogram.start) / 3600).rounded())
        let temperatures = meteogram.points.map(\.hour.temperature)
        let low = format.spokenTemperature(temperatures.min() ?? 0)
        let high = format.spokenTemperature(temperatures.max() ?? 0)
        guard let bar = meteogram.bars.first(where: { format.showsRain($0.amount) }) else {
            return String(localized: LocalizedStringResource(
                "Next \(hours) hours: \(low) to \(high), no rain or snow.",
                comment: "Spoken summary of the chart: how many hours it shows, the lowest and the highest temperature."))
        }
        let time = bar.start.formatted(.inZone(timeZone).weekday(.wide).hour().minute())
        let sentence: LocalizedStringResource = switch bar.kind {
        case .rain: LocalizedStringResource(
            "Next \(hours) hours: \(low) to \(high), first rain \(time).")
        case .snow: LocalizedStringResource(
            "Next \(hours) hours: \(low) to \(high), first snow \(time).")
        case .sleet, .mixed: LocalizedStringResource(
            "Next \(hours) hours: \(low) to \(high), first sleet \(time).")
        case .hail: LocalizedStringResource(
            "Next \(hours) hours: \(low) to \(high), first hail \(time).")
        case .none, .unknown: LocalizedStringResource(
            "Next \(hours) hours: \(low) to \(high), first precipitation \(time).")
        }
        return String(localized: sentence)
    }
}

/// One element for each six-hour mark, lying over its place in the chart.
struct MeteogramSpokenMarks: View {
    let meteogram: Meteogram
    let timeZone: TimeZone
    let leadingWidth: CGFloat
    let plotWidth: CGFloat

    @Environment(\.weatherFormat) private var format

    var body: some View {
        GeometryReader { geometry in
            let duration = meteogram.end.timeIntervalSince(meteogram.start)
            let width = plotWidth * min(6 * 3600 / duration, 1)
            ForEach(meteogram.marks) { mark in
                if let hour = meteogram.point(at: mark.date)?.hour {
                    Color.clear
                        .frame(width: width, height: geometry.size.height)
                        .accessibilityElement()
                        .accessibilityLabel(label(mark, hour: hour))
                        .position(
                            x: leadingWidth + plotWidth * mark.date.timeIntervalSince(meteogram.start) / duration,
                            y: geometry.size.height / 2)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func label(_ mark: Meteogram.Mark, hour: HourForecast) -> Text {
        let time = mark.date.formatted(.inZone(timeZone).weekday(.wide).hour().minute())
        return Text(
            "\(time), \(Text(mark.condition.name)), \(format.spokenTemperature(hour.temperature)), amount \(format.spokenRainAmount(hour.precipitationAmount)), wind \(format.spokenWindSpeed(mark.wind.speed)) from \(format.direction(mark.wind.direction))",
            comment: "Spoken for one time of the chart: time, condition, temperature, rain amount, wind speed and the direction it comes from.")
    }
}

/// The audio graph, with real temperatures and amounts instead of positions.
struct MeteogramAudioGraph: AXChartDescriptorRepresentable {
    let meteogram: Meteogram
    let timeZone: TimeZone
    let format: WeatherFormat

    /// The one made at first is kept, so new numbers or units have to be written into it.
    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        let new = makeChartDescriptor()
        descriptor.summary = new.summary
        descriptor.xAxis = new.xAxis
        descriptor.yAxis = new.yAxis
        descriptor.series = new.series
        descriptor.additionalAxes = new.additionalAxes
    }

    func makeChartDescriptor() -> AXChartDescriptor {
        let start = meteogram.start
        let zone = timeZone
        let format = format
        let hours = max(meteogram.end.timeIntervalSince(start) / 3600, 1)
        let temperatures = meteogram.points.map(\.hour.temperature)
        let low = temperatures.min() ?? 0
        let high = temperatures.max() ?? 0
        let wettest = meteogram.bars.map(\.amount).max() ?? 0

        let time = AXNumericDataAxisDescriptor(
            title: String(localized: "Time", comment: "Axis of the audio graph."), range: 0...hours, gridlinePositions: []
        ) { offset in
            start.addingTimeInterval(offset * 3600).formatted(.inZone(zone).weekday(.wide).hour().minute())
        }
        let temperature = AXNumericDataAxisDescriptor(
            title: String(localized: "Temperature", comment: "Axis of the audio graph."), range: low...max(high, low + 1), gridlinePositions: []
        ) { format.spokenTemperature($0) }
        let rain = AXNumericDataAxisDescriptor(
            title: String(localized: "Rain and snow", comment: "Axis of the audio graph."), range: 0...max(wettest, 1), gridlinePositions: []
        ) { format.spokenRainAmount($0) }

        let points = meteogram.points.map { point in
            AXDataPoint(
                x: point.date.timeIntervalSince(start) / 3600, y: point.hour.temperature,
                additionalValues: [.number(point.hour.precipitationAmount)])
        }
        let descriptor = AXChartDescriptor(
            title: String(localized: "Forecast chart"), summary: MeteogramSummary.text(meteogram, timeZone: zone, format: format),
            xAxis: time, yAxis: temperature,
            series: [AXDataSeriesDescriptor(
                name: String(localized: "Temperature"), isContinuous: true, dataPoints: points)])
        descriptor.additionalAxes = [rain]
        return descriptor
    }
}
