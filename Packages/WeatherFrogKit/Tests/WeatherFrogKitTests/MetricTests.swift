import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct MetricTests {
    private func close(_ value: Double, _ expected: Double, _ tolerance: Double = 0.001) -> Bool {
        abs(value - expected) < tolerance
    }

    @Test func otherUnitsAreConverted() {
        #expect(close(Metric.celsius(.init(value: 212, unit: .fahrenheit)), 100))
        #expect(close(Metric.metresPerSecond(.init(value: 10, unit: .milesPerHour)), 4.4704))
        #expect(close(Metric.millimetres(.init(value: 2, unit: .inches)), 50.8))
        #expect(close(Metric.hectopascals(.init(value: 29.92, unit: .inchesOfMercury)), 1013.2, 0.1))
        #expect(close(Metric.metres(.init(value: 1, unit: .miles)), 1609.344, 0.01))
        #expect(close(Metric.degrees(.init(value: .pi, unit: .radians)), 180))
    }

    @Test func windConvertsAllThreeValues() {
        let wind = Metric.wind(
            speed: .init(value: 36, unit: .kilometersPerHour),
            gust: .init(value: 72, unit: .kilometersPerHour),
            direction: .init(value: 100, unit: .gradians))
        #expect(close(wind.speed, 10))
        #expect(close(wind.gust ?? 0, 20))
        #expect(close(wind.direction, 90))
        let calm = Metric.wind(
            speed: .init(value: 0, unit: .knots), gust: nil, direction: .init(value: 0, unit: .degrees))
        #expect(calm.gust == nil)
    }

    @Test func warningsExpireWithTheEarliestWarning() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
        #expect(Metric.warningsExpiry(warnings: [at(900), at(600)], others: at(60), at(120), at(180)) == at(600))
    }

    @Test func withoutWarningsTheShortestOtherPartDecides() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }
        #expect(Metric.warningsExpiry(warnings: [], others: at(300), at(60), at(180)) == at(60))
        #expect(Metric.warningsExpiry(warnings: [], others: at(30), at(60), at(180)) == at(30))
    }

    @Test func hourStartsOnTheHour() {
        let onTheHour = Date(timeIntervalSinceReferenceDate: 3600 * 1000)
        #expect(Metric.startOfHour(onTheHour) == onTheHour)
        #expect(Metric.startOfHour(onTheHour.addingTimeInterval(3599)) == onTheHour)
    }
}
