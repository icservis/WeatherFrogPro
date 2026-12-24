import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct ForecastModelTests {
    private let clock = TestClock()

    @Test func expiredPartsDisappearAndTheOthersStay() throws {
        let whole = forecast(at: try Places.prague(), date: clock.now, current: 60, hours: 120, days: 180, warnings: 240)
        let rest = try #require(whole.unexpired(at: clock.now.addingTimeInterval(120)))
        #expect(rest.current == nil)
        #expect(rest.hours == nil)
        #expect(rest.days == whole.days)
        #expect(rest.warnings == whole.warnings)
        #expect(whole.unexpired(at: clock.now.addingTimeInterval(240)) == nil)
    }

    @Test func completeOnlyWithAllFourPartsAlive() throws {
        let whole = forecast(at: try Places.prague(), date: clock.now, current: 60)
        #expect(whole.isComplete(at: clock.now.addingTimeInterval(59)))
        #expect(!whole.isComplete(at: clock.now.addingTimeInterval(60)))
        let rest = try #require(whole.unexpired(at: clock.now.addingTimeInterval(60)))
        #expect(!rest.isComplete(at: clock.now))
    }

    @Test(arguments: [50.09, 78.22])
    func sampleSurvivesCoding(latitude: Double) throws {
        let place = try #require(Coordinate(latitude: latitude, longitude: 15.63))
        let sample = Forecast.sample(at: place, date: clock.now)
        let data = try JSONEncoder().encode(sample)
        #expect(try JSONDecoder().decode(Forecast.self, from: data) == sample)
    }
}
