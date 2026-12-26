import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct RiverTests {
    static let widths: [CGFloat] = [320, 402, 640]
    /// Lows and highs of the days, `nil` for a missing one.
    static let rivers: [[(Double, Double)?]] = [
        [(13, 27), (15, 29), (16, 24), (12, 21), (11, 23), (13, 26), (15, 28), (17, 30), (16, 27), (14, 25)],
        [(4, 9)],
        [(5, 5), (5, 5)],
        [(-20, 20), (19, 20), (-20, -20), (-20, 20)],
        [(1, 3), nil, (20, 30), (2, 4)],
    ]

    /// The rows of a river, the open ones 300 pt higher.
    private func stretches(_ days: [(Double, Double)?], text: CGFloat = 1) throws -> [RiverStretch?] {
        let reaches = days.map { $0.flatMap { DayReach($0.0, $0.1) } }
        let scale = try #require(RiverScale(reaches.compactMap(\.self), text: text))
        return reaches.enumerated().map { index, reach in
            reach.map {
                RiverStretch(
                    scale: scale, day: $0, above: index > 0 ? reaches[index - 1] : nil,
                    below: index + 1 < reaches.count ? reaches[index + 1] : nil)
            }
        }
    }

    /// Where the river begins and ends at one height. More than one piece would be a crossing.
    private func pieces(_ path: CGPath, at y: CGFloat, width: CGFloat) -> [ClosedRange<CGFloat>] {
        var found: [ClosedRange<CGFloat>] = []
        var start: CGFloat?
        for x in stride(from: 0, through: width + 1, by: 0.5) {
            let isInside = path.contains(CGPoint(x: x, y: y))
            if isInside, start == nil { start = x }
            if !isInside, let from = start {
                found.append(from...x)
                start = nil
            }
        }
        return found
    }

    @Test(arguments: rivers.indices, widths)
    func isOnePieceOnThePage(river: Int, width: CGFloat) throws {
        for stretch in try stretches(Self.rivers[river]).compactMap(\.self) {
            for height in [stretch.scale.row, stretch.scale.row + 300] {
                let path = stretch.path(in: CGSize(width: width, height: height))
                let box = path.boundingRect
                #expect(box.minX >= stretch.scale.leading - 0.01)
                #expect(box.maxX <= width - stretch.scale.trailing + 0.01)
                #expect(box.minY >= -0.01)
                #expect(box.maxY <= height + 0.01)
                for y in stride(from: CGFloat(3), to: height - 3, by: 1) {
                    let pieces = pieces(path.cgPath, at: y, width: width)
                    try #require(pieces.count == 1, "at \(y)")
                    #expect(pieces[0].upperBound - pieces[0].lowerBound > 6)
                }
            }
        }
    }

    @Test(arguments: rivers.indices)
    func rowsMeetWhereTheyTouch(river: Int) throws {
        let rows = try stretches(Self.rivers[river])
        for (above, below) in zip(rows, rows.dropFirst()) {
            guard let above, let below else { continue }
            // An open day above a closed one.
            let height = above.scale.row + 240
            let end = pieces(above.path(in: CGSize(width: 402, height: height)).cgPath, at: height - 0.05, width: 402)
            let start = pieces(below.path(in: CGSize(width: 402, height: 52)).cgPath, at: 0.05, width: 402)
            try #require(end.count == 1 && start.count == 1)
            #expect(abs(end[0].lowerBound - start[0].lowerBound) <= 1)
            #expect(abs(end[0].upperBound - start[0].upperBound) <= 1)
        }
    }

    @Test func endsBeforeAMissingDay() throws {
        let rows = try stretches(Self.rivers[4])
        let first = try #require(rows[0])
        #expect(rows[1] == nil)
        #expect(first.below == nil)
        #expect(first.path(in: CGSize(width: 402, height: 52)).boundingRect.maxY < 51)
        let next = try #require(rows[2])
        #expect(next.above == nil)
    }

    @Test func anOpenDayKeepsItsWidthBesideItsWords() throws {
        let rows = try stretches(Self.rivers[0])
        let row = try #require(rows[2])
        let path = row.path(in: CGSize(width: 402, height: 352))
        let banks = row.scale.banks(row.day, width: 402)
        for y in stride(from: CGFloat(27), to: 325, by: 10) {
            let piece = try #require(pieces(path.cgPath, at: y, width: 402).first)
            #expect(abs(piece.lowerBound - banks.lowerBound) <= 1)
            #expect(abs(piece.upperBound - banks.upperBound) <= 1)
        }
    }

    @Test func standsWhereTheDrawingHasIt() throws {
        let rows = try stretches(Self.rivers[0])
        let row = try #require(rows[0])
        let banks = row.scale.banks(row.day, width: 402)
        #expect(abs(banks.lowerBound - 231.26) < 0.01)
        #expect(abs(banks.upperBound - 324.11) < 0.01)
    }

    @Test func withoutNumbersThereIsNoRiver() {
        #expect(DayReach(.nan, 4) == nil)
        #expect(DayReach(3, .infinity) == nil)
        #expect(RiverScale([]) == nil)
    }
}

struct UnbrokenDaysTests {
    @Test func namesTheMissingDays() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Prague"))
        let now = try Date("2026-10-24T08:00:00Z", strategy: .iso8601)
        // The clocks go back on the 25th. The 26th and the 27th are missing.
        let starts = ["2026-10-23T22:00:00Z", "2026-10-24T22:00:00Z", "2026-10-27T23:00:00Z"]
        let days = try starts.map { DayForecast.made(date: try Date($0, strategy: .iso8601)) }
        let all = ForecastDay.unbroken(days, timeZone: zone, now: now)
        #expect(all.map { $0.forecast != nil } == [true, true, false, false, true])
        #expect(try all[2].date == Date("2026-10-25T23:00:00Z", strategy: .iso8601))
        #expect(ForecastDay.unbroken([], timeZone: zone, now: now).isEmpty)
        #expect(ForecastDay.unbroken([days[0]], timeZone: zone, now: now).count == 1)
    }
}

extension DayForecast {
    fileprivate static func made(date: Date) -> DayForecast {
        DayForecast(
            date: date, condition: .clear, symbolName: "sun.max", high: 20, low: 10, precipitation: .none,
            precipitationChance: 0, precipitationAmount: 0, snowfall: 0, uvIndex: 1,
            wind: Wind(speed: 1, gust: nil, direction: 0),
            sun: SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: nil, dusk: nil))
    }
}
