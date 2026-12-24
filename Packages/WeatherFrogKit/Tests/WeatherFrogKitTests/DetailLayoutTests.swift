import Testing
@testable import WeatherFrogKit

struct DetailLayoutTests {
    @Test(arguments: [
        (844.0, 390.0, false, DetailLayout.chart),
        // The largest iPhone, and a closed iPhone Duo without the bar at its side.
        (956, 440, false, .chart),
        (594, 466, false, .chart),
        (900, 479, false, .chart),
        (900, 480, false, .wide),
        // Low but upright is not a phone on its side.
        (380, 420, false, .pages),
        (390, 844, false, .pages),
        (699, 800, false, .pages),
        (700, 800, false, .wide),
        (999, 800, true, .pages),
        (1000, 800, true, .wide),
    ])
    func layoutFollowsTheRoom(width: Double, height: Double, hasLargeText: Bool, expected: DetailLayout) {
        #expect(DetailLayout(width: width, height: height, hasLargeText: hasLargeText) == expected)
    }

    @Test(arguments: [
        (WeatherCondition.rain, -3.0, false, Sky.night),
        (.snow, -3, true, .frost),
        (.rain, 3, true, .wet),
        (.cloudy, 0, true, .day),
    ])
    func skyFollowsTheWeather(condition: WeatherCondition, temperature: Double, isDaylight: Bool, expected: Sky) {
        #expect(Sky(condition: condition, temperature: temperature, isDaylight: isDaylight) == expected)
    }
}
