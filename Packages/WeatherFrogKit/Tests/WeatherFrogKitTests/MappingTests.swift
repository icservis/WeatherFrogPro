import Foundation
import Testing
import WeatherKit
@testable import WeatherFrogKit

/// WeatherKit uses the same names as we do.
private typealias Condition = WeatherFrogKit.WeatherCondition

@Suite struct MappingTests {
    @Test func everyConditionOfTheServiceHasOurOwn() {
        #expect(!WeatherKit.WeatherCondition.allCases.isEmpty)
        for condition in WeatherKit.WeatherCondition.allCases {
            #expect(WeatherKitMapping.condition(condition) != .unknown, "\(condition.rawValue)")
        }
    }

    @Test func conditionsThatMatterForAlerts() {
        let table: [(WeatherKit.WeatherCondition, Condition)] = [
            (.rain, .rain),
            (.heavyRain, .heavyRain),
            (.freezingRain, .freezingRain),
            (.freezingDrizzle, .freezingRain),
            (.snow, .snow),
            (.heavySnow, .heavySnow),
            (.blizzard, .heavySnow),
            (.thunderstorms, .thunderstorm),
            (.isolatedThunderstorms, .thunderstorm),
            (.scatteredThunderstorms, .thunderstorm),
            (.strongStorms, .severeStorm),
            (.tropicalStorm, .severeStorm),
            (.hurricane, .severeStorm),
            (.hail, .hail),
            (.foggy, .fog),
        ]
        for (theirs, ours) in table {
            #expect(WeatherKitMapping.condition(theirs) == ours, "\(theirs.rawValue)")
        }
    }

    @Test func everyKindOfPrecipitationIsKnown() {
        #expect(!Precipitation.allCases.isEmpty)
        for kind in Precipitation.allCases {
            let ours = WeatherKitMapping.precipitation(kind)
            #expect(ours != .unknown, "\(kind.rawValue)")
            #expect(ours.rawValue == kind.rawValue)
        }
    }

    @Test func severityAndAvailabilityKeepTheirNames() {
        for severity in WeatherSeverity.allCases {
            #expect(WeatherKitMapping.severity(severity).rawValue == severity.rawValue)
        }
        let kinds: [WeatherAvailability.AvailabilityKind] = [.available, .temporarilyUnavailable, .unsupported, .unknown]
        for kind in kinds {
            #expect(WeatherKitMapping.coverage(kind).rawValue == kind.rawValue)
        }
    }
}
