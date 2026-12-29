import Foundation
import WeatherFrogKit

/// All that is written about one stop of a drive, and what VoiceOver says of it.
struct RoadWords: Sendable, Hashable {
    /// `nil` as long as no weather is known.
    let degrees: String?
    /// "09:35, Snow", or the time alone.
    let title: String
    let town: String
    /// What falls in the hour, in fog how far one sees, else the wind. Without weather why there is none.
    let detail: String
    /// The number with all its words.
    let spoken: String
    /// What VoiceOver says of its weather, or why there is none.
    let spokenWeather: String
    /// All as short as somebody needs it who goes from stop to stop.
    let spokenStop: String

    init(_ stop: RoadDrive.Stop, of drive: RoadDrive, format: WeatherFormat) {
        let time = drive.trip.time(at: stop.stop, format)
        town = drive.name(of: stop.stop)
        switch stop.weather {
        case .known(let reading):
            let hour = reading.hour
            let condition = String(localized: hour.condition.name)
            let number = format.spokenTemperature(hour.temperature)
            degrees = format.temperature(hour.temperature)
            title = "\(time), \(condition)"
            detail = Self.detail(hour, format, isSpoken: false)
            spoken = [number, title, town, Self.detail(hour, format, isSpoken: true)].joined(separator: ", ")
            spokenWeather = "\(condition), \(number)"
        case .onItsWay, .tooFar, .failed:
            degrees = nil
            title = time
            detail = switch stop.weather {
            case .onItsWay:
                String(localized: "Loading the weather…", comment: "Shown while the forecast is being fetched.")
            case .tooFar: Self.tooFar
            case .known, .failed:
                String(localized: "No weather for this place", comment: "In place of the weather of a stop on a drive.")
            }
            spoken = [time, town, detail].joined(separator: ", ")
            spokenWeather = detail
        }
        spokenStop = [town, time, spokenWeather].joined(separator: ", ")
    }

    static var tooFar: String {
        String(
            localized: "The forecast does not reach that far.",
            comment: "In place of the weather of a stop that one reaches after the last hour of the forecast.")
    }

    private static func detail(_ hour: HourForecast, _ format: WeatherFormat, isSpoken: Bool) -> String {
        if format.showsRain(hour.precipitationAmount) {
            let amount = isSpoken
                ? format.spokenRainAmount(hour.precipitationAmount) : format.rainAmount(hour.precipitationAmount)
            return String(
                localized: "\(amount) an hour", comment: "Rain or snow at a stop of a drive, as in 1.6 mm.")
        }
        if hour.condition == .fog, let sight = sight(hour.visibility, format, isSpoken: isSpoken) {
            return String(localized: "You see about \(sight)", comment: "In fog on a drive. A distance, as in 300 m.")
        }
        let speed = isSpoken ? format.spokenWindSpeed(hour.wind.speed) : format.windSpeed(hour.wind.speed)
        return String(localized: "Wind \(speed)", comment: "Chart readout: wind speed.")
    }

    /// In fog a kilometre is too long a measure, and more exact than fifty metres nobody knows it.
    private static func sight(_ meters: Double, _ format: WeatherFormat, isSpoken: Bool) -> String? {
        guard meters.isFinite, meters >= 0 else { return nil }
        // Britain counts its roads in miles and fog in metres.
        let isMetric = format.locale.measurementSystem != .us
        let near = Measurement(value: meters, unit: UnitLength.meters).converted(to: isMetric ? .meters : .feet)
        let step: Double = isMetric ? 50 : 100
        guard near.value < 1000 else {
            let far = format.visibilityParts(meters)
            return "\(far.value) \(far.unit)"
        }
        let value = max(1, (near.value / step).rounded()) * step
        return Measurement(value: value, unit: near.unit).formatted(
            .measurement(
                width: isSpoken ? .wide : .abbreviated, usage: .asProvided,
                numberFormatStyle: .number.grouping(.never).precision(.fractionLength(0)))
                .locale(format.locale))
    }
}
