import CoreGraphics
import Testing
import WeatherFrogKit

struct LyingRiverTests {
    private let columns = RiverColumns(count: 4, column: 50, open: (1, 300), top: 110, height: 200)

    @Test func theOpenDayTakesItsRoomAndTheNextOnesFollow() {
        #expect(columns.lefts == [0, 50, 350, 400])
        #expect(columns.width == 450)
        #expect(columns.bottom == 176)
    }

    @Test func theWarmestAndTheColdestTouchTheEnds() throws {
        let river = try #require(LyingRiver([DayReach(10, 20), DayReach(5, 12), DayReach(8, 25), DayReach(9, 9)]))
        #expect(river.y(25, in: columns) == columns.top)
        #expect(river.y(5, in: columns) == columns.bottom)
        let flat = river.banks(try #require(DayReach(9, 9)), in: columns)
        #expect(abs(flat.upperBound - flat.lowerBound - 12) < 0.01)
        #expect(flat.lowerBound >= columns.top && flat.upperBound <= columns.bottom)
    }

    @Test func aMissingDayPartsTheRiver() throws {
        let river = try #require(LyingRiver([DayReach(10, 20), nil, DayReach(8, 25), DayReach(9, 14)]))
        let path = river.path(in: columns)
        #expect(!path.contains(CGPoint(x: 200, y: 140)))
        #expect(path.contains(CGPoint(x: 375, y: 140)))
        #expect(LyingRiver([nil, nil]) == nil)
    }

    @Test func columnsMoveFromOneStateToTheNext() {
        var moving = columns
        let closed = RiverColumns(count: 4, column: 50, top: 110, height: 180)
        var way = closed.animatableData - columns.animatableData
        way.scale(by: 0.5)
        moving.animatableData = columns.animatableData + way
        #expect(moving.widths == [50, 175, 50, 50])
        #expect(moving.height == 190)
    }

    @Test func theNowDotStaysInTheRiver() throws {
        let river = try #require(LyingRiver([DayReach(10, 20), DayReach(5, 12), DayReach(8, 25), DayReach(9, 14)]))
        for celsius in [-30.0, 10, 15, 60] {
            let dot = try #require(river.now(celsius, in: columns))
            let banks = river.banks(try #require(DayReach(10, 20)), in: columns)
            #expect(dot.y - 5 >= banks.lowerBound && dot.y + 5 <= banks.upperBound)
        }
    }
}
