import Foundation
import Testing
@testable import WeatherFrogKit

enum Places {
    static func prague() throws -> Coordinate { try #require(Coordinate(latitude: 50.09, longitude: 14.42)) }
    static func oslo() throws -> Coordinate { try #require(Coordinate(latitude: 59.91, longitude: 10.75)) }
    static func sydney() throws -> Coordinate { try #require(Coordinate(latitude: -33.87, longitude: 151.21)) }
    static func lima() throws -> Coordinate { try #require(Coordinate(latitude: -12.05, longitude: -77.04)) }
}

/// The sample forecast with a chosen lifetime per part, counted from `date`.
func forecast(
    at place: Coordinate, date: Date,
    current: TimeInterval = 3600, hours: TimeInterval = 3600,
    days: TimeInterval = 3600, warnings: TimeInterval = 3600
) -> Forecast {
    let sample = Forecast.sample(at: place, date: date)
    func dated<Value>(_ part: Expiring<Value>?, _ lifetime: TimeInterval) -> Expiring<Value>? {
        part.map { Expiring($0.value, expires: date.addingTimeInterval(lifetime)) }
    }
    return Forecast(
        place: place, fetchedAt: date,
        current: dated(sample.current, current), hours: dated(sample.hours, hours),
        days: dated(sample.days, days), warnings: dated(sample.warnings, warnings))
}

func temporaryDirectory() -> URL {
    FileManager.default.temporaryDirectory
        .appending(path: "wfk-\(UUID().uuidString)", directoryHint: .isDirectory)
}
