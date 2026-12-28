import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

@Suite struct SkyHandTests {
    @Test func theWholeSky() throws {
        let hand = try #require(SkyHand("cloud:0.5, fall:snow,strength:0.8,fog:0,storm:0,wind:0.2,sun:12,side:-0.5"))
        let sky = hand.applied(to: SkyWeather(fog: 1, hasLightning: true))
        #expect(sky == SkyWeather(cloud: 0.5, fall: .snow, strength: 0.8, wind: 0.2, sunHeight: 12, sunSide: -0.5))
        #expect(!hand.changesForecast)
    }

    @Test func whatIsNotNamedStays() throws {
        let sky = SkyWeather(cloud: 1, fall: .rain, strength: 0.4, sunHeight: 3)
        #expect(try #require(SkyHand("wind:-1")).applied(to: sky).cloud == 1)
        #expect(try #require(SkyHand("fall:none")).applied(to: sky).strength == 0)
        #expect(try #require(SkyHand("word:cloudy,degrees:7")).changesForecast)
    }

    /// What is not a number cannot be stored, and the page says then that there is no weather.
    @Test(arguments: ["partlyCloudy", "fog", "snow", "thunderstorm"])
    func aWordLeavesOnlyNumbers(word: String) throws {
        let date = Date(timeIntervalSince1970: 1_798_372_800)
        let hour = HourForecast(
            date: date, condition: .cloudy, symbolName: "cloud", isDaylight: true, temperature: 12, feelsLike: 11,
            dewPoint: 5, precipitation: .none, precipitationChance: 0, precipitationAmount: 0, snowfall: 0,
            humidity: 0.7, pressure: 1012, cloudCover: 0.9, visibility: 20_000, uvIndex: 1,
            wind: Wind(speed: 3, gust: nil, direction: 200))
        let now = CurrentWeather(
            date: date, condition: .cloudy, symbolName: "cloud", isDaylight: true, temperature: 12, feelsLike: 11,
            dewPoint: 5, humidity: 0.7, pressure: 1012, cloudCover: 0.9, visibility: 20_000, uvIndex: 1,
            wind: Wind(speed: 3, gust: nil, direction: 200))
        let end = date.addingTimeInterval(3600)
        let forecast = Forecast(
            place: try #require(Coordinate(latitude: 60, longitude: 11)), fetchedAt: date,
            current: Expiring(now, expires: end),
            hours: Expiring([hour], expires: end), days: nil, warnings: nil)
        let changed = try #require(SkyHand("word:\(word)")).applied(to: forecast)
        #expect(changed.current?.value.condition.rawValue == word)
        #expect(try JSONDecoder().decode(Forecast.self, from: JSONEncoder().encode(changed)) == changed)
    }

    @Test(arguments: ["cloud", "cloud:much", "clouds:1", "word:nice", "fall:frogs", "sun:nan"])
    func aSlipIsNoPicture(text: String) {
        #expect(SkyHand(text) == nil)
    }
}

/// Tiles are laid side by side, so what leaves one on the right has to come in on the left.
@Suite struct SkyTileTests {
    @Test func aStrokeOverTheSideComesInOnTheOther() throws {
        let size = CGSize(width: 40, height: 30)
        let picture = SkyPicture.tile("stroke", size: size, scale: 1, reach: 6) { context in
            context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            context.fill(CGRect(x: 37, y: 27, width: 6, height: 6))
        }
        let image = try #require(picture.paint())
        let bytes = try #require(image.dataProvider?.data as Data?)
        func alpha(_ x: Int, _ y: Int) -> UInt8 { bytes[y * image.bytesPerRow + x * 4 + 3] }
        #expect([alpha(39, 29), alpha(0, 0), alpha(39, 0), alpha(0, 29)] == [255, 255, 255, 255])
        #expect(alpha(20, 15) == 0)
    }

    @Test func rainIsThere() throws {
        #expect(try #require(RainTile().picture.paint()).width == 520)
        #expect(RainTile().picture != RainTile(seed: 3).picture)
        #expect(RainTile().picture == RainTile().picture)
    }
}
