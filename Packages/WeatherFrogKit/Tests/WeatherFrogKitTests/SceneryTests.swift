import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct SceneryTests {
    @Test(arguments: [
        (WeatherCondition.clear, 10.0, false, Backdrop.night), (.clear, -0.4, false, .night),
        (.clear, -0.5, false, .frost), (.rain, -0.5, true, .frost), (.clear, -0.4, true, .sun),
        (.rain, 35, true, .rain), (.snow, 1, true, .rain), (.clear, 30, true, .heat), (.clear, 29.9, true, .sun),
        (.heat, 20, true, .heat), (.cloudy, 30, true, .heat), (.mostlyCloudy, 10, true, .cloud),
        (.cloudy, 10, true, .cloud), (.fog, 10, true, .cloud), (.haze, 10, true, .cloud), (.wind, 10, true, .cloud),
        (.unknown, 10, true, .cloud), (.partlyCloudy, 10, true, .sun), (.mostlyClear, 10, true, .sun),
        (.cold, 10, true, .sun),
    ])
    func backdrop(condition: WeatherCondition, temperature: Double, daylight: Bool, expected: Backdrop) {
        #expect(Backdrop(condition: condition, temperature: temperature, isDaylight: daylight) == expected)
    }

    @Test(arguments: WeatherCondition.allCases)
    func falling(condition: WeatherCondition) {
        let snow: Set<WeatherCondition> = [.lightSnow, .snow, .heavySnow, .sleet]
        let rain: Set<WeatherCondition> = [
            .drizzle, .rain, .heavyRain, .freezingRain, .hail, .thunderstorm, .severeStorm,
        ]
        #expect(Falling(condition) == (snow.contains(condition) ? .snow : rain.contains(condition) ? .rain : .none))
    }

    @Test func aWholeDayIsFrostOnlyWhenTheHighIsBelowZero() throws {
        let date = try TestZone("Europe/Prague").at(1, 10)
        #expect(Scenery(day: dayWithHigh(date, 3, low: -8)).backdrop == .sun)
        #expect(Scenery(day: dayWithHigh(date, -1, low: -8, condition: .snow))
            == Scenery(condition: .snow, temperature: -1, isDaylight: true))
        #expect(Scenery(day: dayWithHigh(date, -1, low: -8)).backdrop == .frost)
    }
}
