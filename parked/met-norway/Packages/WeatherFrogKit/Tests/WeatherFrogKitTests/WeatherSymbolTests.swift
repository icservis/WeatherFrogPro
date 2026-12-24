import Foundation
import Testing
@testable import WeatherFrogKit

private struct SymbolList: Decodable {
    let codes: [String]
    let withDayNightPolarTwilight: [String]

    static func load() throws -> SymbolList {
        try JSONDecoder().decode(SymbolList.self, from: Fixtures.data("symbol-codes.json"))
    }
}

@Suite struct WeatherSymbolTests {
    @Test func conditionsAreExactlyMETsCodes() throws {
        let codes = try SymbolList.load().codes
        #expect(codes.count == 41)
        #expect(Set(WeatherCondition.allCases.map(\.rawValue)) == Set(codes))
        for code in codes {
            #expect(WeatherSymbol(code: code).condition?.rawValue == code)
        }
    }

    @Test(arguments: WeatherSymbol.Variant.allCases)
    func parsesVariants(variant: WeatherSymbol.Variant) throws {
        for code in try SymbolList.load().withDayNightPolarTwilight {
            let symbol = WeatherSymbol(code: "\(code)_\(variant.rawValue)")
            #expect(symbol.condition?.rawValue == code)
            #expect(symbol.variant == variant)
            #expect(symbol.code == "\(code)_\(variant.rawValue)")
        }
    }

    @Test(arguments: ["forecast-oslo.json", "forecast-prague.json", "forecast-longyearbyen.json"])
    func everyCodeInTheFixtureIsKnown(fixture: String) throws {
        let forecast = try Forecast(data: Fixtures.data(fixture))
        let symbols = forecast.steps
            .flatMap { [$0.next1Hours, $0.next6Hours, $0.next12Hours] }
            .compactMap { $0?.symbol }
        let text = String(decoding: try Fixtures.data(fixture), as: UTF8.self)

        #expect(symbols.count == text.components(separatedBy: "\"symbol_code\"").count - 1)
        #expect(symbols.allSatisfy { $0.condition != nil })
    }

    @Test(arguments: ["frograin", "frograin_day", "clearsky_dawn", "clearsky_day_extra", "clearsky_", ""])
    func unknownCodesKeepTheirText(code: String) {
        let symbol = WeatherSymbol(code: code)
        #expect(symbol == .unknown(code))
        #expect(symbol.code == code)
        #expect(symbol.condition == nil)
    }

    @Test func unknownCodesAndConfidenceDoNotFailTheForecast() throws {
        let original = String(decoding: try Fixtures.data("forecast-oslo.json"), as: UTF8.self)
        let changed = original
            .replacingOccurrences(of: "\"cloudy\"", with: "\"frograin\"")
            .replacingOccurrences(of: "\"uncertain\"", with: "\"no idea\"")
        try #require(changed != original)

        let forecast = try Forecast(data: Data(changed.utf8))

        #expect(forecast.steps.count == 84)
        #expect(forecast.steps.contains { $0.next6Hours?.symbol == .unknown("frograin") })
        #expect(forecast.steps.contains { $0.next12Hours?.symbolConfidence == .unknown("no idea") })
    }
}
