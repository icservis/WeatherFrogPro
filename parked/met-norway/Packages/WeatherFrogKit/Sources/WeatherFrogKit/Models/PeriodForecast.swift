/// A forecast for the hours following a step (1, 6 or 12).
/// Precipitation in mm, probabilities in percent, temperatures in °C.
public struct PeriodForecast: Sendable, Hashable {
    public let symbol: WeatherSymbol?
    public let symbolConfidence: SymbolConfidence?
    public let precipitationAmount: Double?
    public let precipitationAmountMin: Double?
    public let precipitationAmountMax: Double?
    public let probabilityOfPrecipitation: Double?
    public let probabilityOfThunder: Double?
    public let airTemperatureMin: Double?
    public let airTemperatureMax: Double?
}

extension PeriodForecast: Decodable {
    private enum CodingKeys: String, CodingKey {
        case summary, details
    }

    private struct Summary: Decodable {
        let symbol_code: WeatherSymbol?
        let symbol_confidence: SymbolConfidence?
    }

    private struct Details: Decodable {
        let precipitation_amount: Double?
        let precipitation_amount_min: Double?
        let precipitation_amount_max: Double?
        let probability_of_precipitation: Double?
        let probability_of_thunder: Double?
        let air_temperature_min: Double?
        let air_temperature_max: Double?
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let summary = try container.decodeIfPresent(Summary.self, forKey: .summary)
        let details = try container.decodeIfPresent(Details.self, forKey: .details)
        self.init(
            symbol: summary?.symbol_code,
            symbolConfidence: summary?.symbol_confidence,
            precipitationAmount: details?.precipitation_amount,
            precipitationAmountMin: details?.precipitation_amount_min,
            precipitationAmountMax: details?.precipitation_amount_max,
            probabilityOfPrecipitation: details?.probability_of_precipitation,
            probabilityOfThunder: details?.probability_of_thunder,
            airTemperatureMin: details?.air_temperature_min,
            airTemperatureMax: details?.air_temperature_max
        )
    }
}
