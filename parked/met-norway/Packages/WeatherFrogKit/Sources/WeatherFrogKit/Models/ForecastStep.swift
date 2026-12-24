import Foundation

public struct ForecastStep: Sendable, Hashable {
    public let time: Date
    public let instant: InstantWeather
    public let next1Hours: PeriodForecast?
    public let next6Hours: PeriodForecast?
    public let next12Hours: PeriodForecast?
}

extension ForecastStep: Decodable {
    private enum CodingKeys: String, CodingKey {
        case time, data
    }

    private struct Values: Decodable {
        struct Instant: Decodable {
            let details: InstantWeather
        }

        let instant: Instant
        let next_1_hours: PeriodForecast?
        let next_6_hours: PeriodForecast?
        let next_12_hours: PeriodForecast?
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let values = try container.decode(Values.self, forKey: .data)
        self.init(
            time: try METDate.decode(from: container, forKey: .time),
            instant: values.instant.details,
            next1Hours: values.next_1_hours,
            next6Hours: values.next_6_hours,
            next12Hours: values.next_12_hours
        )
    }
}
