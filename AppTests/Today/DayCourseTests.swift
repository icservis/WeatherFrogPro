import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct DayCourseTests {
    private static let start = Date(timeIntervalSince1970: 1_781_215_200) // 12 June 2026, midnight in Prague

    private func hours(_ clocks: [Int], temperature: (Int) -> Double = { Double($0) }) -> [HourForecast] {
        clocks.map { clock in
            HourForecast(
                date: Self.start + Double(clock) * 3600, condition: .clear, symbolName: "sun.max", isDaylight: true,
                temperature: temperature(clock), feelsLike: 0, dewPoint: 0, precipitation: .none,
                precipitationChance: 0, precipitationAmount: 0, snowfall: 0, humidity: 0, pressure: 0, cloudCover: 0,
                visibility: 0, uvIndex: 0, wind: Wind(speed: 0, gust: nil, direction: 0))
        }
    }

    @Test func aMissingHourIsAGap() throws {
        let reach = try #require(DayReach(0, 23))
        let course = try #require(DayCourse(hours([8, 9, 10, 14, 15]), reach: reach))
        #expect(course.runs.map(\.count) == [3, 2])
        #expect(course.runs[1][0].time == 6)
        #expect(course.length == 7)
    }

    @Test func staysInTheRiver() throws {
        let reach = try #require(DayReach(5, 6))
        let course = try #require(DayCourse(hours(Array(0..<24)) { Double($0 % 3) * 20 - 20 }, reach: reach))
        let box = course.path(between: 240...260, hour: 6).boundingRect
        #expect(box.minX >= 240)
        #expect(box.maxX <= 260)
    }

    @Test func noDifferenceRunsDownTheMiddle() throws {
        let reach = try #require(DayReach(5, 5))
        let course = try #require(DayCourse(hours([1, 2, 3]) { _ in 5 }, reach: reach))
        let box = course.path(between: 200...212, hour: 6).boundingRect
        #expect(box.minX == 206)
        #expect(box.maxX == 206)
    }

    @Test func twoHoursMakeNoLine() throws {
        let reach = try #require(DayReach(1, 2))
        #expect(DayCourse(hours([22, 23]), reach: reach) == nil)
    }

    @Test(arguments: [Array(0..<24), Array(9..<24), Array(17..<24)])
    func partsDoNotLieOnEachOther(clocks: [Int]) throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let reach = try #require(DayReach(0, 23))
        let course = try #require(DayCourse(hours(clocks), reach: reach))
        let places = course.places(of: [.morning, .day, .evening], day: Self.start, timeZone: zone, gap: 3.7)
        #expect(places.count == 3)
        for (one, next) in zip(places, places.dropFirst()) { #expect(next - one >= 3.7 - 0.001) }
    }
}
