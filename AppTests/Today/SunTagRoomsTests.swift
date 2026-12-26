import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct SunTagRoomsTests {
    /// "18:28" and "6:28 PM", and the words in Czech and English as measured at the usual text size.
    private static let shortTime = CGSize(width: 56, height: 26)
    private static let longTime = CGSize(width: 80, height: 26)
    private static let word: CGFloat = 45

    /// Prague on the given day, sunrise and sunset as long before and after noon as they are there.
    private func rooms(
        _ date: String, width: CGFloat, time: CGSize, clock: Double = 9.7
    ) throws -> (rooms: SunTagRooms, arc: SunArc) {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let day = LocalDay(try Date("\(date)T10:00:00Z", strategy: .iso8601), timeZone: zone).interval
        let place = try #require(Coordinate(latitude: 50.09, longitude: 14.42))
        let arc = SunArc(day: day, place: place, daylight: .length(hours: 12, minutes: 0))
        let up = try #require(arc.span(over: arc.horizon))
        return (
            SunTagRooms(
                arc: arc, width: width, sunrise: day.start + up.lowerBound * day.duration,
                sunset: day.start + up.upperBound * day.duration, now: day.start + clock * 3600, time: time), arc)
    }

    private static let days = [
        "2026-06-21", "2026-08-18", "2026-09-20", "2026-09-28", "2026-10-05", "2026-10-16", "2026-11-03", "2026-12-21",
    ]

    @Test(arguments: days, [320, 375, 402, 440])
    func bothTimesFitClearOfEachOtherAndOfTheArc(_ date: String, width: CGFloat) throws {
        for time in [Self.shortTime, Self.longTime] {
            for clock in stride(from: 0.0, to: 24, by: 0.5) {
                let (rooms, arc) = try rooms(date, width: width, time: time, clock: clock)
                #expect(rooms.sunrise.lowerBound >= 20 && rooms.sunset.upperBound <= width - 20)
                #expect(rooms.sunrise.upperBound < rooms.sunset.lowerBound)
                for room in [rooms.sunrise, rooms.sunset] {
                    // A word of a name fits everywhere, so that at worst it takes two lines.
                    #expect(room.upperBound - room.lowerBound >= Self.word)
                }
                if rooms.isBeside {
                    let line = try #require(arc.span(over: arc.horizon - 34))
                    #expect(rooms.sunrise.upperBound < line.lowerBound * width - 3)
                    #expect(rooms.sunset.lowerBound > line.upperBound * width + 3)
                }
                // The narrowest page has to write "6:28 PM" smaller, but never smaller than the view allows.
                let needed = time.width * (width > 320 || time == Self.shortTime ? 0.85 : 0.65)
                #expect(rooms.sunrise.upperBound - rooms.sunrise.lowerBound >= needed)
            }
        }
    }

    /// The rain of the drawing: 10 h 44 min of daylight.
    @Test func aShortDayHasItsTimesBesideTheArcAsDrawn() throws {
        #expect(try rooms("2026-10-16", width: 402, time: Self.shortTime).rooms.isBeside)
        #expect(try !rooms("2026-06-21", width: 402, time: Self.shortTime).rooms.isBeside)
    }

    @Test(arguments: days)
    func theTimesStayWhereTheyAreAllDay(_ date: String) throws {
        let places = try stride(from: 0.0, to: 24, by: 0.25).map {
            try rooms(date, width: 320, time: Self.shortTime, clock: $0).rooms.isBeside
        }
        #expect(Set(places).count == 1)
    }
}
