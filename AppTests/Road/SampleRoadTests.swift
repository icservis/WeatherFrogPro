import Foundation
import Testing
import WeatherFrogKit

struct SampleRoadTests {
    private let prague = RoadFakes.prague.coordinate, brno = RoadFakes.brno.coordinate

    @Test func itLeadsFromOnePlaceToTheOther() throws {
        let road = try #require(SampleRoad(from: prague, to: brno)).road
        let first = try #require(road.points.first), last = try #require(road.points.last)
        #expect(Coordinate(latitude: first.latitude, longitude: first.longitude) == prague)
        #expect(Coordinate(latitude: last.latitude, longitude: last.longitude) == brno)
        // Some 185 km as the crow flies, and a little more with the bends.
        #expect((185_000..<215_000).contains(road.length))
        #expect((2 * 3600..<2.5 * 3600).contains(road.duration))
        #expect(SampleRoad(from: prague, to: prague) == nil)
    }

    @Test func itGoesTheShortWayOverTheDateLine() throws {
        let west = try #require(Coordinate(latitude: -17, longitude: 179.5))
        let east = try #require(Coordinate(latitude: -17, longitude: -179.5))
        let road = try #require(SampleRoad(from: west, to: east)).road
        #expect(road.length < 130_000)
        #expect(road.points.allSatisfy { abs($0.longitude) > 179 })
    }

    /// In the order of the road, and the ends keep the weather of their own page.
    @Test func eachPartHasItsOwnWeather() throws {
        let sample = try #require(SampleRoad(from: prague, to: brno))
        let words = [0.2, 0.4, 0.6, 0.8, 0.95].map { share in
            let point = sample.road.point(at: share)
            return Coordinate(latitude: point.latitude, longitude: point.longitude).flatMap(sample.weather)?.word
        }
        #expect(words == [.fog, .snow, .rain, .partlyCloudy, .clear])
        #expect(sample.weather(at: prague) == nil && sample.weather(at: brno) == nil)
        #expect(sample.weather(at: RoadFakes.tabor.coordinate) == nil)
    }

    /// Longer than the four hours that `-skyWeather` changes.
    @Test func theWeatherHoldsForTheWholeForecast() throws {
        let forecast = Forecast.sample(at: brno, date: .now)
        let snow = try #require(SkyHand("word:snow,degrees:-2")).applied(to: forecast, hours: .infinity)
        #expect(snow.hours?.value.allSatisfy { $0.condition == .snow && $0.precipitation == .snow } == true)
    }
}
