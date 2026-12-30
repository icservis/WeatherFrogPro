import Foundation
import Testing
@testable import WeatherFrogKit

struct RoadSummaryTests {
    private let zone: TestZone

    init() throws { zone = try TestZone("Europe/Prague") }

    /// Stops an hour apart, so each speaks for half an hour before and after it.
    private func summary(
        _ hazards: [RoadHazard?], leaving: Date? = nil, hours: Double? = nil, zones: [TimeZone]? = nil
    ) throws -> RoadSummary? {
        let leaving = try leaving ?? zone.at(6, 10, 8)
        let trip = try madeTrip(
            stops: hazards.count, hours: hours ?? Double(hazards.count - 1), leaving: leaving,
            zones: zones ?? [zone.timeZone])
        let forecasts = try roadForecasts(hazards, from: leaving.addingTimeInterval(-3600))
        return RoadSummary(trip: trip, readings: trip.readings(forecasts, at: leaving))
    }

    @Test(arguments: [
        ([.dry, .dry, .dry], "Dry all the way.", "Celou cestu sucho."),
        ([.dry, .snow, .dry], "Snow, 08:30 to 09:30.", "Sníh od 8:30 do 9:30."),
        ([.rain, .rain, .rain], "Rain, 08:00 to 10:00.", "Déšť od 8:00 do 10:00."),
        ([.dry, .dry, .fog], "Fog, 09:30 to 10:00.", "Mlha od 9:30 do 10:00."),
        ([.ice, .dry], "Freezing rain, 08:00 to 08:30.", "Mrznoucí déšť od 8:00 do 8:30."),
        ([.storm, .dry], "Storms, 08:00 to 08:30.", "Bouře od 8:00 do 8:30."),
        ([.dry, .rain, .snow, .dry], "Rain and snow, 08:30 to 10:30.", "Déšť a sníh od 8:30 do 10:30."),
        ([.fog, .snow, .rain, .rain], "Fog, snow and rain, 08:00 to 11:00.", "Mlha, sníh a déšť od 8:00 do 11:00."),
        ([.rain, .dry, .snow], "Rain, 08:00 to 08:30, and snow, 09:30 to 10:00.",
         "Déšť od 8:00 do 8:30, pak sníh od 9:30 do 10:00."),
        ([.fog, .rain, .dry, .ice, .storm],
         "Fog and rain, 08:00 to 09:30, and freezing rain and storms, 10:30 to 12:00.",
         "Mlha a déšť od 8:00 do 9:30, pak mrznoucí déšť a bouře od 10:30 do 12:00."),
        // Rain that turns to snow is no snow from its first minute.
        ([.fog, .dry, .rain, .snow], "Fog, 08:00 to 08:30, and rain and snow, 09:30 to 11:00.",
         "Mlha od 8:00 do 8:30, pak déšť a sníh od 9:30 do 11:00."),
        // The same two are told once, in whichever order they come again.
        ([.rain, .snow, .dry, .snow, .rain], "Rain and snow, 08:00 to 09:30 and 10:30 to 12:00.",
         "Déšť a sníh od 8:00 do 9:30 a od 10:30 do 12:00."),
        ([.rain, .dry, .rain], "Rain, 08:00 to 08:30 and 09:30 to 10:00.",
         "Déšť od 8:00 do 8:30 a od 9:30 do 10:00."),
    ] as [([RoadHazard?], String, String)])
    func sentences(hazards: [RoadHazard?], english: String, czech: String) throws {
        let summary = try #require(try summary(hazards))
        #expect(summary.text(format("en_GB")) == english)
        #expect(summary.text(format("cs_CZ")) == czech)
    }

    @Test(arguments: [
        ([nil, .rain, .dry], "Rain, 08:30 to 09:30.", "Déšť od 8:30 do 9:30."),
        // No time runs across what is not known.
        ([.rain, nil, .rain], "Rain, 08:00 to 08:30 and 09:30 to 10:00.", "Déšť od 8:00 do 8:30 a od 9:30 do 10:00."),
    ] as [([RoadHazard?], String, String)])
    func aStopWithoutWeather(hazards: [RoadHazard?], english: String, czech: String) throws {
        let summary = try #require(try summary(hazards))
        #expect(summary.text(format("en_GB")) == english)
        #expect(summary.text(format("cs_CZ")) == czech)
    }

    /// Times of a dry stretch would sound as if it were wet outside of it.
    @Test(arguments: [[nil, nil], [.dry, nil, .dry], [.dry, .dry, nil], [nil, .dry]] as [[RoadHazard?]])
    func nothingBadIsKnownButNotOfEveryStop(hazards: [RoadHazard?]) throws {
        #expect(try summary(hazards) == nil)
    }

    @Test func aShortDryGapIsNoGap() throws {
        // Stops 39 minutes apart, then 40, then as far as the plan aims for.
        #expect(try #require(try summary([.rain, .dry, .rain], hours: 78.0 / 60)).parts.count == 1)
        #expect(try #require(try summary([.rain, .dry, .rain], hours: 80.0 / 60)).parts.count == 2)
        let usual = try #require(try summary([.storm, .dry, .fog], hours: 110.0 / 60))
        #expect(usual.text(format("en_GB")) == "Storms, 08:00 to 08:30, and fog, 09:25 to 09:50.")
    }

    /// The neighbours with the least dry road between them become one, so that no bad part goes unsaid.
    @Test(arguments: [
        ([.rain, .dry, .rain, .dry, .dry, .snow], "Rain, 08:00 to 10:30, and snow, 12:30 to 13:00."),
        ([.rain, .dry, .dry, .fog, .dry, .snow], "Rain, 08:00 to 08:30, and fog and snow, 10:30 to 13:00."),
        // Of gaps that are as long as each other the first goes first.
        ([.snow, .dry, .fog, .dry, .rain, .dry, .rain, .rain],
         "Snow and rain, 08:00 to 12:30, and rain, 13:30 to 15:00."),
        // The gaps are compared again after each step.
        ([.fog, .dry, .dry, .dry, .rain, .dry, .snow, .dry, .dry, .rain],
         "Fog, 08:00 to 08:30, and rain and snow, 11:30 to 17:00."),
    ] as [([RoadHazard?], String)])
    func moreThanTwoParts(hazards: [RoadHazard?], english: String) throws {
        #expect(try #require(try summary(hazards)).text(format("en_GB")) == english)
    }

    /// Beside another part only two kinds have room, the worst of all that became one.
    @Test func partsThatBecomeOneKeepTheirTwoWorstKinds() throws {
        let summary = try #require(try summary([.storm, .dry, .dry, .rain, .fog, .dry, .fog, .ice]))
        #expect(summary.text(format("en_GB")) == "Storms, 08:00 to 08:30, and rain and freezing rain, 10:30 to 15:00.")
    }

    @Test(arguments: [
        // Nothing can become one, so the two worst are told.
        ([.snow, nil, .fog, nil, .rain], "Snow, 08:00 to 08:30, and rain, 11:30 to 12:00."),
        // The least gap is the one that is not known.
        ([.rain, nil, .snow, .dry, .dry, .rain], "Rain, 08:00 to 08:30, and snow and rain, 09:30 to 13:00."),
        // Two become one, and still three are left.
        ([.fog, nil, .rain, .dry, .snow, nil, .rain], "Rain and snow, 09:30 to 12:30, and rain, 13:30 to 14:00."),
    ] as [([RoadHazard?], String)])
    func partsNeverBecomeOneAcrossAStopWithoutWeather(hazards: [RoadHazard?], english: String) throws {
        #expect(try #require(try summary(hazards)).text(format("en_GB")) == english)
    }

    @Test func onlyTheThreeWorstKinds() throws {
        let summary = try #require(try summary([.storm, .fog, .rain, .rain, .snow, .ice]))
        #expect(summary.text(format("en_GB")) == "Storms, snow and freezing rain, 08:00 to 13:00.")
    }

    /// Each time by the clock where one is then, but nothing seems shorter than it is or runs backwards.
    @Test func twoTimeZones() throws {
        let west = [zone.timeZone, try TestZone("Europe/London").timeZone]
        func text(_ hazards: [RoadHazard], hours: Double, zones: [TimeZone]) throws -> String {
            try #require(try summary(hazards, hours: hours, zones: zones)).text(format("en_GB"))
        }
        #expect(try text([.rain, .rain], hours: 0.75, zones: west) == "Rain, 08:00 to 08:45.")
        #expect(try text([.rain, .rain, .dry], hours: 2, zones: west) == "Rain, 08:00 to 09:30.")
        #expect(try text([.dry, .rain, .rain], hours: 2, zones: west) == "Rain, 08:30 to 10:00.")
        #expect(try text([.rain, .rain, .dry], hours: 2, zones: west.reversed()) == "Rain, 07:00 to 09:30.")
        // The dry hour would not be seen by the clock of London, two hours are.
        #expect(try text([.rain, .dry, .rain], hours: 2, zones: west) == "Rain, 08:00 to 08:30 and 09:30 to 10:00.")
        #expect(try text([.rain, .dry, .rain], hours: 4, zones: west) == "Rain, 08:00 to 09:00 and 10:00 to 11:00.")
    }

    /// 10 June 2026 is a Wednesday.
    @Test func aDayOrMoreOnTheRoad() throws {
        let rain = [RoadHazard](repeating: .rain, count: 12)
        for (hours, english, czech) in [
            (23.0, "Rain, 08:00 to 07:00.", "Déšť od 8:00 do 7:00."),
            (24, "Rain, 08:00 to Thu 08:00.", "Déšť od 8:00 do čt 8:00."),
            (32, "Rain, 08:00 to Thu 16:00.", "Déšť od 8:00 do čt 16:00."),
        ] {
            let summary = try #require(try summary(rain, hours: hours))
            #expect(summary.text(format("en_GB")) == english)
            #expect(summary.text(format("cs_CZ")) == czech)
        }
        let late = try #require(try summary([.dry, .dry, .dry, .dry, .dry, .snow], hours: 30))
        #expect(late.text(format("en_GB")) == "Snow, Thu 11:00 to 14:00.")
    }

    @Test func overMidnight() throws {
        let summary = try #require(try summary([.dry, .snow, .dry], leaving: try zone.at(1, 10, 23)))
        #expect(summary.text(format("cs_CZ")) == "Sníh od 23:30 do 0:30.")
    }

    /// In 2026 the clocks go from 2:00 to 3:00 on 29 March, and from 3:00 back to 2:00 on 25 October.
    @Test func theClocksChange() throws {
        let spring = try #require(try summary([.dry, .snow, .dry], leaving: try zone.at(3, 29, 1)))
        #expect(spring.text(format("en_GB")) == "Snow, 01:30 to 03:30.")
        let autumn = try #require(try summary([.dry, .rain, .rain, .dry], leaving: try zone.at(10, 25, 1)))
        #expect(autumn.text(format("en_GB")) == "Rain, 01:30 to 03:30.")
        #expect(autumn.parts.map(\.length) == [7200])
        // From 2:30 by the clock of the summer.
        let hour = try #require(try summary([.rain, .rain], leaving: try zone.at(10, 25, 1) + 5400))
        #expect(hour.text(format("en_GB")) == "Rain, 02:30 to 03:30.")
    }

    @Test func timesInStepsOfFiveMinutes() throws {
        let summary = try #require(try summary([.dry, .snow, .dry], leaving: try zone.at(6, 10, 8, 8)))
        #expect(summary.text(format("en_GB")) == "Snow, 08:40 to 09:40.")
        // Two minutes on the road.
        let short = try #require(try self.summary([.snow, .snow], leaving: try zone.at(6, 10, 8, 8), hours: 0.03))
        #expect(short.text(format("en_GB")) == "Snow, 08:10 to 08:15.")
    }

    @Test func aTwelveHourClock() throws {
        let summary = try #require(try summary([.dry, .snow, .dry], leaving: try zone.at(6, 10, 14)))
        #expect(summary.text(format("en_US")) == "Snow, 2:30\u{202F}PM to 3:30\u{202F}PM.")
        let czech = summary.text(format("cs_CZ@hours=h12"))
        #expect(czech.hasPrefix("Sníh od 2:30") && czech.hasSuffix(".") && !czech.hasSuffix(".."))
    }
}
