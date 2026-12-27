import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct SunStandTests {
    private static let days = [
        "2026-01-15", "2026-02-10", "2026-03-20", "2026-04-20", "2026-05-15", "2026-05-24", "2026-06-21", "2026-07-20",
        "2026-07-28", "2026-08-18", "2026-09-28", "2026-10-16", "2026-10-25", "2026-11-03", "2026-11-20", "2026-12-21",
    ]
    /// Reykjavík has nights and days of three hours, in Ushuaia the seasons are the other way round.
    private static let places: [(Double, Double, String)] = [
        (50.09, 14.42, "Europe/Prague"), (64.14, -21.9, "Atlantic/Reykjavik"), (78.22, 15.65, "Arctic/Longyearbyen"),
        (-0.18, -78.47, "America/Guayaquil"), (-33.87, 151.21, "Australia/Sydney"), (59.91, 10.75, "Europe/Oslo"),
        (65.0, 25.5, "Europe/Helsinki"), (-54.8, -68.3, "America/Argentina/Ushuaia"),
    ]

    private struct Moment {
        let arc: SunArc
        let stand: SunStand
        let share: CGFloat
        let times: ClosedRange<CGFloat>?
    }

    /// Every quarter of an hour of a day, with the times where the page writes them.
    private func moments(_ place: (Double, Double, String), _ date: String, width: CGFloat) throws -> [Moment] {
        let zone = try #require(TimeZone(identifier: place.2))
        let day = LocalDay(try Date("\(date)T12:00:00Z", strategy: .iso8601), timeZone: zone).interval
        let coordinate = try #require(Coordinate(latitude: place.0, longitude: place.1))
        let plain = SunArc(day: day, place: coordinate, daylight: .length(hours: 12, minutes: 0))
        let up = plain.span(over: plain.horizon)
        let daylight: Daylight = up == nil ? .polarNight
            : up == 0...1 ? .polarDay : .length(hours: 12, minutes: 0)
        let arc = SunArc(day: day, place: coordinate, daylight: daylight)
        return stride(from: 0.0, to: 24, by: 0.25).map { hour in
            var times: ClosedRange<CGFloat>?
            if arc.kind == .rises, let up {
                let rooms = SunTagRooms(
                    arc: arc, width: width, sunrise: day.start + up.lowerBound * day.duration,
                    sunset: day.start + up.upperBound * day.duration, now: day.start + hour * 3600,
                    time: CGSize(width: 56, height: 26))
                if !rooms.isBeside { times = rooms.sunrise.lowerBound...rooms.sunset.upperBound }
            }
            let share = CGFloat(hour / 24)
            return Moment(
                arc: arc, stand: SunStand(arc: arc, width: width, share: share, times: times), share: share,
                times: times)
        }
    }

    private func word(_ stand: SunStand) -> CGRect {
        CGRect(
            x: stand.word.x - SunStand.wordSize.width / 2, y: stand.word.y - SunStand.wordSize.height / 2,
            width: SunStand.wordSize.width, height: SunStand.wordSize.height)
    }

    @Test(arguments: days, [320, 375, 402, 440, 500, 600, 679])
    func theWordTouchesNeitherTheSignNorTheTimesNorTheEdge(_ date: String, width: CGFloat) throws {
        for place in Self.places {
            for moment in try moments(place, date, width: width) {
                let (stand, arc) = (moment.stand, moment.arc)
                let word = word(stand)
                #expect(word.minX >= 4 && word.maxX <= width - 4)
                let radius = stand.isUp ? SunStand.sun : SunStand.moon
                // The nearest point of the word.
                let near = CGPoint(
                    x: min(max(stand.center.x, word.minX), word.maxX), y: min(max(stand.center.y, word.minY), word.maxY))
                #expect(hypot(near.x - stand.center.x, near.y - stand.center.y) >= radius + 2)
                // The title stands close over the drawing.
                #expect(word.minY >= -6)
                if let times = moment.times {
                    let names = CGRect(
                        x: times.lowerBound, y: arc.horizon + SunStand.names, width: times.upperBound - times.lowerBound,
                        height: 44)
                    #expect(!word.intersects(names), "\(place.2) \(moment.share * 24)")
                }
            }
        }
    }

    @Test(arguments: days, [320, 375, 402, 440, 500, 600, 679])
    func neitherTheLineNorTheGroundRunsThroughTheWord(_ date: String, width: CGFloat) throws {
        for place in Self.places {
            for moment in try moments(place, date, width: width) {
                let word = word(moment.stand)
                let ground = moment.arc.horizon
                #expect(word.maxY < ground || word.minY > ground, "\(place.2) \(moment.share * 24)")
                let isFree = stride(from: word.minX, through: word.maxX, by: 1).allSatisfy { x in
                    let y = moment.arc.height(at: x / width)
                    return y + 2 < word.minY || y - 2 > word.maxY
                }
                #expect(isFree, "\(place.2) \(moment.share * 24)")
            }
        }
    }

    @Test(arguments: days, [320, 375, 402, 440, 500, 600, 679])
    func theSignStaysOnThePageAndClearOfTheTimes(_ date: String, width: CGFloat) throws {
        for place in Self.places {
            for moment in try moments(place, date, width: width) {
                let (stand, arc) = (moment.stand, moment.arc)
                let radius = stand.isUp ? SunStand.sun : SunStand.moon
                #expect(stand.center.x - radius >= 0 && stand.center.x + radius <= width)
                #expect(stand.isUp == (arc.height(at: moment.share) < arc.horizon - 2))
                // The ground hides what is under it of the sun.
                if stand.isUp { #expect(stand.center.y <= arc.horizon) }
                if !stand.isUp, let times = moment.times {
                    let isBeside = stand.center.x + radius < times.lowerBound || stand.center.x - radius > times.upperBound
                    #expect(isBeside || stand.center.y + radius < arc.horizon + SunStand.names)
                }
            }
        }
    }

    /// It may step aside for the edge or a time, but not further than that takes.
    @Test func theSignStandsAtItsTime() throws {
        for date in Self.days {
            for moment in try moments(Self.places[0], date, width: 402) {
                #expect(abs(moment.stand.center.x - moment.share * 402) <= 22)
            }
        }
    }
}
