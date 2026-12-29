import Foundation
import Testing
import WeatherFrogKit

struct RoadWordsTests {
    private let format = WeatherFormat(
        choices: UnitChoices(temperature: .celsius, wind: .metersPerSecond, rain: .millimeters),
        locale: Locale(identifier: "en_GB"))

    private func words(
        _ stop: Int, _ weather: RoadSamples.Weather = .known, format: WeatherFormat? = nil
    ) throws -> RoadWords {
        let drive = try #require(RoadSamples.drive(.normal, weather))
        return RoadWords(drive.stops[stop], of: drive, format: format ?? self.format)
    }

    @Test func theStopsOfTheDrawing() throws {
        let snow = try words(2)
        #expect(snow.degrees == "\u{2212}1°" && snow.title == "09:35, Snow" && snow.town == "České Budějovice")
        #expect(snow.detail.replacing("\u{A0}", with: " ") == "1.6 mm an hour")
        #expect(try words(1).detail.contains("300") && words(1).detail.hasPrefix("You see about "))
        #expect(try words(5).detail.contains("Wind 5"))
        #expect(snow.spoken.contains("Celsius") && snow.spoken.contains("millimetres"))
        #expect(snow.spokenStop.hasPrefix("České Budějovice, 09:35, Snow, "))
    }

    @Test func whereRoadsAreMeasuredInMilesFogIsMeasuredInFeet() throws {
        let american = WeatherFormat(locale: Locale(identifier: "en_US"))
        #expect(try words(1, format: american).detail.contains("ft"))
    }

    @Test(arguments: [
        (RoadSamples.Weather.coming, "Loading the weather…"), (.failed, "No weather for this place"),
        (.tooFar, "The forecast does not reach that far."),
    ])
    func withoutWeatherThereAreWordsAndNoNumber(_ weather: RoadSamples.Weather, _ detail: String) throws {
        let words = try words(5, weather)
        #expect(words.degrees == nil && words.detail == detail && !words.title.contains(","))
        #expect(words.spoken.hasSuffix(detail) && words.spokenStop.hasSuffix(detail))
    }

    // MARK: The whole drive

    private func report(_ weather: RoadSamples.Weather) throws -> RoadReport {
        RoadReport(try #require(RoadSamples.drive(.normal, weather)))
    }

    @Test func whatIsMissing() throws {
        #expect(try report(.known).missing == nil && report(.known).summary != nil)
        #expect(try report(.partly).spoken(format).hasSuffix(" No weather for 1 of 6 places."))
        #expect(try report(.failed).spoken(format).hasPrefix("The weather service can't be reached."))
        // An answer may still come.
        #expect(try report(.coming).missing == nil && report(.coming).summary == nil)
        #expect(try report(.partly).missing == .part(1, of: 6))
        #expect(try report(.failed).missing == .all(.offline))
        // The stop says it by itself.
        #expect(try report(.tooFar).missing == nil)
    }

    @Test func aDriveBeyondTheForecast() throws {
        let known = try #require(RoadSamples.drive(.normal, .known))
        let drive = RoadDrive(
            from: known.from, to: known.to, trip: known.trip,
            stops: known.stops.map { RoadDrive.Stop(stop: $0.stop, arrival: $0.arrival, weather: .tooFar) },
            read: 0, summary: nil, warnings: [], leaving: known.leaving)
        #expect(RoadReport(drive).missing == .tooFar)
    }
}
