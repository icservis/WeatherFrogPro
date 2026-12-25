import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct WindFromTests {
    @Test(arguments: [
        (0.0, WindFrom.north), (22.4, .north), (22.5, .northEast), (90, .east), (135, .southEast), (180, .south),
        (225, .southWest), (270, .west), (315, .northWest), (337.5, .north), (360, .north), (-90, .west),
        (-22.6, .northWest), (810, .east), (-720, .north), (-1e-15, .north),
    ])
    func direction(degrees: Double, expected: WindFrom) {
        #expect(WindFrom(Wind(speed: 3, gust: nil, direction: degrees)) == expected)
    }

    @Test func calmAndNonsense() {
        #expect(WindFrom(Wind(speed: 0.49, gust: nil, direction: 90)) == .calm)
        #expect(WindFrom(Wind(speed: 0.5, gust: nil, direction: 90)) == .east)
        #expect(WindFrom(Wind(speed: .nan, gust: nil, direction: 90)) == nil)
        #expect(WindFrom(Wind(speed: 3, gust: nil, direction: .infinity)) == nil)
    }

    @Test(arguments: zip(WindFrom.allCases, [
        ("Calm", "Bezvětří"), ("Wind from the north", "Severní vítr"),
        ("Wind from the north-east", "Severovýchodní vítr"), ("Wind from the east", "Východní vítr"),
        ("Wind from the south-east", "Jihovýchodní vítr"), ("Wind from the south", "Jižní vítr"),
        ("Wind from the south-west", "Jihozápadní vítr"), ("Wind from the west", "Západní vítr"),
        ("Wind from the north-west", "Severozápadní vítr"),
    ]))
    func texts(wind: WindFrom, expected: (String, String)) {
        #expect(wind.text(locale: Locale(identifier: "en_GB")) == expected.0)
        #expect(wind.text(locale: Locale(identifier: "cs_CZ")) == expected.1)
    }
}
