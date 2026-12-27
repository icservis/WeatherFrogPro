import Foundation
import WeatherFrogKit

/// One hour as a whole sentence for VoiceOver.
enum HourSentence {
    static func text(
        _ hour: HourForecast, isNow: Bool, isFirstOfDay: Bool, timeZone: TimeZone, format: WeatherFormat
    ) -> String {
        let clock = Date.FormatStyle.inZone(timeZone).hour().minute()
        let time = isNow
            ? String(localized: "Now", comment: "In place of the time, under the running hour.")
            : hour.date.formatted(isFirstOfDay ? clock.weekday(.wide) : clock)
        let breeze = String(
            localized: "wind \(format.spokenWindSpeed(hour.wind.speed))",
            comment: "Spoken for one hour. A speed with its unit.")
        return [
            time, String(localized: hour.condition.name), format.spokenTemperature(hour.temperature),
            precipitation(hour, format: format), breeze,
        ].compactMap(\.self).joined(separator: ", ")
    }

    private static func precipitation(_ hour: HourForecast, format: WeatherFormat) -> String? {
        let rain = RainText(chance: hour.precipitationChance, amount: hour.precipitationAmount, format: format)
        let amount = rain.amount == nil ? nil : format.spokenRainAmount(hour.precipitationAmount)
        return switch (rain.chance, amount) {
        case (let chance?, let amount?):
            String(localized: "chance of precipitation \(chance), amount \(amount)", comment: "Spoken for one hour.")
        case (let chance?, nil):
            String(localized: "chance of precipitation \(chance)", comment: "Spoken for one hour.")
        case (nil, let amount?):
            String(localized: "precipitation \(amount)", comment: "Spoken for one hour. The variable is an amount.")
        case (nil, nil):
            // Rain can be measured, or be the hour's condition, without an amount worth naming.
            Falling(hour.condition) != .none ? nil : String(
                localized: "dry",
                comment: "In place of a chance and an amount when neither rain nor snow is expected.")
        }
    }
}
