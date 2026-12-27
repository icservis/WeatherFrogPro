import Testing
@testable import WeatherFrogKit

@Suite struct PageLayoutTests {
    @Test(arguments: [
        (900.0, 479.0, false, PageLayout.chart), (900, 480, false, .column), (479, 479, false, .phone),
        (679, 900, false, .phone), (680, 900, false, .column), (999, 900, false, .column),
        (1000, 900, false, .places), (999, 900, true, .phone), (1000, 900, true, .column),
        (1400, 900, true, .column), (900, 400, true, .chart),
        // The largest iPhone, and a closed iPhone Duo without the bar at its side.
        (956, 440, false, .chart), (594, 466, false, .chart),
        // Low but upright is not a phone on its side.
        (380, 420, false, .phone),
        (0, 0, false, .phone), (.nan, 900, false, .phone),
        (900, .nan, false, .column), (.nan, .nan, true, .phone),
    ])
    func layout(width: Double, height: Double, largeText: Bool, expected: PageLayout) {
        #expect(PageLayout(width: width, height: height, hasLargeText: largeText) == expected)
    }
}
