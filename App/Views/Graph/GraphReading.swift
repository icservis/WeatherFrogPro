import Foundation
import WeatherFrogKit

/// What is written about one hour.
struct GraphReading: Hashable {
    struct Row: Hashable {
        let name: String
        let value: String
    }

    let time: String
    let temperature: String
    let condition: String
    /// Without a name it is a sentence about the days to come.
    let rain: Row
    let isWet: Bool
    let wind: Row?
    let gust: String?
    /// What VoiceOver says after the hour's own sentence: where the wind comes from, its gusts, the days to come.
    let spokenRest: [String]

    /// - Parameter current: for the running hour what is measured, as on every other page.
    init(
        _ hour: HourForecast, isFirst: Bool, current: CurrentWeather?, layout: GraphLayout, outlook: String?,
        timeZone: TimeZone, format: WeatherFormat
    ) {
        let isNow = isFirst && layout.startsNow
        let current = isNow ? current : nil
        // As on Today, where a number that was forecast stands under "Forecast for 14:00".
        if current != nil {
            time = String(localized: "Now", comment: "In place of the time, under the running hour.")
        } else {
            time = Self.clock(hour.date, timeZone: timeZone, format: format)
        }
        temperature = format.temperature(current?.temperature ?? hour.temperature)
        condition = String(localized: (current?.condition ?? hour.condition).name)

        isWet = format.showsRain(hour.precipitationAmount)
        if isNow, layout.bars.isEmpty, let outlook {
            rain = Row(name: "", value: outlook)
        } else {
            let amount = format.rainAmount(hour.precipitationAmount)
            rain = Row(
                name: isWet ? hour.precipitation.caption : layout.isSnow ? .snowCaption : .rainCaption,
                value: isWet ? "\(amount), \(format.percent(hour.precipitationChance))" : amount)
        }

        let air = current?.wind ?? hour.wind
        let from = WindFrom(air)
        wind = air.speed.isFinite
            ? Row(
                name: String(localized: "Wind", comment: "Setting: the unit of wind speed."),
                value: [format.windSpeed(air.speed), from?.short].compactMap(\.self).joined(separator: " "))
            : nil
        gust = air.gust.map(format.windSpeed)
        let gusts = air.gust.map {
            String(localized: "Gusts \(format.spokenWindSpeed($0))", comment: "Chart readout: speed of wind gusts.")
        }
        spokenRest = [from?.text(locale: format.locale), gusts, rain.name.isEmpty ? rain.value : nil]
            .compactMap(\.self)
    }

    /// An hour the forecast has nothing for.
    init(missing date: Date, timeZone: TimeZone, format: WeatherFormat) {
        time = Self.clock(date, timeZone: timeZone, format: format)
        temperature = "\u{2013}"
        condition = String(localized: "No hourly forecast")
        (rain, isWet, wind, gust, spokenRest) = (Row(name: "", value: ""), false, nil, nil, [])
    }

    private static func clock(_ date: Date, timeZone: TimeZone, format: WeatherFormat) -> String {
        var style = Date.FormatStyle(locale: format.locale, timeZone: timeZone).weekday(.abbreviated).hour().minute()
        style.capitalizationContext = .beginningOfSentence
        return date.formatted(style)
    }
}

extension PrecipitationKind {
    fileprivate var caption: String {
        switch self {
        case .snow: .snowCaption
        case .sleet, .mixed:
            String(localized: "Sleet", comment: "Sleet as a weather condition and as a kind of precipitation.")
        case .hail: String(localized: "Hail", comment: "Hail as a weather condition and as a kind of precipitation.")
        case .rain, .none, .unknown: .rainCaption
        }
    }
}

extension String {
    fileprivate static var snowCaption: String {
        String(
            localized: "chart.snow", defaultValue: "Snow",
            comment: "Before the amount of snow in one hour of the chart, as in Snow 2 mm.")
    }

    fileprivate static var rainCaption: String {
        String(
            localized: "chart.rain", defaultValue: "Rain",
            comment: "Before the amount of rain or snow in one hour of the chart, as in Rain 2 mm.")
    }
}

extension WindFrom {
    /// The letters of a compass. None for calm air.
    var short: String? { short(in: .main) }

    func short(in bundle: Bundle) -> String? {
        switch self {
        case .calm: nil
        case .north: String(
            localized: "compass.north", defaultValue: "N", bundle: bundle, comment: "Short for north, on a compass.")
        case .northEast: String(
            localized: "compass.northEast", defaultValue: "NE", bundle: bundle, comment: "Short for north-east, on a compass.")
        case .east: String(
            localized: "compass.east", defaultValue: "E", bundle: bundle, comment: "Short for east, on a compass.")
        case .southEast: String(
            localized: "compass.southEast", defaultValue: "SE", bundle: bundle, comment: "Short for south-east, on a compass.")
        case .south: String(
            localized: "compass.south", defaultValue: "S", bundle: bundle, comment: "Short for south, on a compass.")
        case .southWest: String(
            localized: "compass.southWest", defaultValue: "SW", bundle: bundle, comment: "Short for south-west, on a compass.")
        case .west: String(
            localized: "compass.west", defaultValue: "W", bundle: bundle, comment: "Short for west, on a compass.")
        case .northWest: String(
            localized: "compass.northWest", defaultValue: "NW", bundle: bundle, comment: "Short for north-west, on a compass.")
        }
    }
}
