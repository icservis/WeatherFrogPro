import Foundation
import SwiftUI
import Testing
import WeatherFrogKit

struct WeatherFadeTests {
    private static let zone = TimeZone(identifier: "Europe/Prague")!
    private static let forecast = Forecast.sample(
        .sun, at: Coordinate(latitude: 50.0755, longitude: 14.4378)!, date: SampleMood.sun.moment, timeZone: zone)

    private static func without(current isGone: Bool) -> Forecast {
        Forecast(
            place: forecast.place, fetchedAt: forecast.fetchedAt, current: isGone ? nil : forecast.current,
            hours: forecast.hours, days: forecast.days, warnings: forecast.warnings)
    }

    @Test func whatWasMeasuredFadesIn() throws {
        let headline = try #require(Self.without(current: false).headline(at: SampleMood.sun.moment))
        #expect(WeatherFade(to: headline, sky: nil).animation == WeatherFade.usual)
    }

    /// Then a number that no longer holds would be seen under the forecast.
    @Test func theForecastThatStandsInIsThereAtOnce() throws {
        let headline = try #require(Self.without(current: true).headline(at: SampleMood.sun.moment))
        #expect(WeatherFade(to: headline, sky: nil).animation == nil)
        #expect(WeatherFade(to: nil, sky: nil).animation == nil)
    }

    @Test func anotherPlaceIsThereAtOnce() throws {
        let headline = try #require(Self.without(current: false).headline(at: SampleMood.sun.moment))
        #expect(WeatherFade(to: headline, sky: nil, isSamePlace: false).animation == nil)
    }

    /// Or each step of a window that grows would fade.
    @Test func aNumberIsTheSameAtEverySize() {
        let large = TemperatureFigure("−14°", height: 188), small = TemperatureFigure("-14°", height: 120)
        #expect(large.signs == small.signs && large.scaled(0.5).signs == large.signs)
        #expect(large.signs != TemperatureFigure("14°", height: 188).signs)
        #expect(TemperatureFigure("1°", height: 188).signs != TemperatureFigure("11°", height: 188).signs)
        #expect(TemperatureFigure(nil, height: 188).signs.isEmpty)
    }

    // MARK: The way to a new place

    @MainActor private static func fade(_ animation: Animation?) -> WeatherFade {
        var fade = WeatherFade()
        fade.animation = animation
        return fade
    }

    @Test @MainActor func thePageMovesWhileNewerWeatherFadesIn() {
        let renewal = WeatherRenewal<String>(), start = ContinuousClock.now
        renewal.follow("9°", Self.fade(WeatherFade.usual), at: start)
        #expect(!renewal.isRunning(at: start), "The first is not newer than any.")
        renewal.follow("15°", Self.fade(WeatherFade.usual), at: start + .seconds(10))
        // Its size is known only after a second pass, with the same words.
        renewal.follow("15°", Self.fade(WeatherFade.usual), at: start + .seconds(10.1))
        #expect(renewal.isRunning(at: start + .seconds(10.1)))
        #expect(!renewal.isRunning(at: start + .seconds(10.01 + SkyMotor.fade)))
    }

    @Test @MainActor func whatIsThereAtOnceTakesItsPlaceAtOnce() {
        let renewal = WeatherRenewal<String>(), start = ContinuousClock.now
        renewal.follow("9°", Self.fade(WeatherFade.usual), at: start)
        renewal.follow("15°", Self.fade(WeatherFade.usual), at: start + .seconds(1))
        renewal.follow("10°", Self.fade(nil), at: start + .seconds(1.2))
        #expect(!renewal.isRunning(at: start + .seconds(1.2)))
    }

    /// What goes slips behind what stays if it has no place of its own.
    @Test func whatFallsStaysBeforeTheClouds() {
        let order: [SkyVeil.Level] = [.stars, .clouds, .silver, .fall, .sparse, .bold, .before]
        #expect(order.map(\.rawValue) == order.map(\.rawValue).sorted())
    }
}
