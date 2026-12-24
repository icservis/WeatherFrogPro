import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct HourContainingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func theHourThatRunsNow() {
        let hours = madeHours(from: start, count: 3)
        #expect(hours.hour(containing: start)?.date == start)
        #expect(hours.hour(containing: start.addingTimeInterval(3599))?.date == start)
        #expect(hours.hour(containing: start.addingTimeInterval(3600))?.date == hours[1].date)
        #expect(hours.hour(containing: start.addingTimeInterval(-1)) == nil)
        #expect(hours.hour(containing: start.addingTimeInterval(3 * 3600)) == nil)
    }
}
