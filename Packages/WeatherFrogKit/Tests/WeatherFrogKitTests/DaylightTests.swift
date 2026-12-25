import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct DaylightTests {
    private let rise: Date

    init() throws {
        rise = try TestZone("Europe/Prague").at(6, 10, 4)
    }

    private func daylight(sunrise: Date?, noon: Date?, sunset: Date?) -> Daylight? {
        Daylight(SunTimes(dawn: nil, sunrise: sunrise, noon: noon, sunset: sunset, dusk: nil))
    }

    @Test func lengthPolarAndUnknown() {
        let set = rise.addingTimeInterval(16 * 3600 + 17 * 60 + 40)
        #expect(daylight(sunrise: rise, noon: rise, sunset: set) == .length(hours: 16, minutes: 18))
        #expect(daylight(sunrise: nil, noon: rise, sunset: nil) == .polarDay)
        #expect(daylight(sunrise: nil, noon: nil, sunset: nil) == .polarNight)
        #expect(daylight(sunrise: rise, noon: rise, sunset: nil) == nil)
        #expect(daylight(sunrise: nil, noon: nil, sunset: set) == nil)
        // Around the midnight sun the sun can set before it rises.
        #expect(daylight(sunrise: set, noon: rise, sunset: rise) == nil)
    }

    @Test(arguments: [
        (Daylight.length(hours: 16, minutes: 18), "Daylight 16 h 18 min", "Den trvá 16 h 18 min"),
        (.polarDay, "The sun does not set", "Slunce nezapadá"),
        (.polarNight, "The sun does not rise", "Slunce nevychází"),
    ])
    func texts(daylight: Daylight, english: String, czech: String) {
        #expect(daylight.text(locale: Locale(identifier: "en_GB")) == english)
        #expect(daylight.text(locale: Locale(identifier: "cs_CZ")) == czech)
    }
}
