import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct HourMarksTests {
    private let zone: TestZone
    private let start: Date

    init() throws {
        zone = try TestZone("Europe/Prague")
        start = try zone.at(6, 10, 9)
    }

    private func marks(_ temperatures: [Double], symbols: [String] = []) -> [HourMark] {
        let hours = madeHours(from: start, count: temperatures.count) {
            madeHour($1, temperature: temperatures[$0], symbol: symbols.indices.contains($0) ? symbols[$0] : "cloud")
        }
        return HourMark.marks(for: hours, timeZone: zone.timeZone, now: start) { "\(Int($0.temperature))°" }
    }

    private func figured(_ temperatures: [Double]) -> [Int] {
        marks(temperatures).enumerated().filter(\.element.showsFigure).map(\.offset)
    }

    @Test func emptyList() {
        #expect(marks([]).isEmpty)
    }

    @Test func symbolAtTheStartAndAtEveryChange() {
        let result = marks([1, 1, 1, 1], symbols: ["sun.max", "sun.max", "cloud", "sun.max"])
        #expect(result.map(\.showsSymbol) == [true, false, true, true])
    }

    @Test func figureWhenItChangesOrAfterSixHours() {
        #expect(figured([10, 10, 11, 11, 10]) == [0, 2, 4])
        // Five hours are too few for a warmest and a coldest; 15 hours of one day have both at the start.
        #expect(figured(Array(repeating: 10, count: 15)) == [0, 6, 12])
    }

    @Test func warmestAndColdestOfADayWithMoreThanFiveHours() {
        // 20.4 and 19.6 show the same figure, the real warmest is marked too.
        let day: [Double] = [15, 19.6, 19.7, 20.4, 19.9, 19.8]
        let shownRounded = HourMark.marks(
            for: madeHours(from: start, count: 6) { madeHour($1, temperature: day[$0]) },
            timeZone: zone.timeZone, now: start) { "\(Int($0.temperature.rounded()))°" }
        #expect(shownRounded.map(\.showsFigure) == [true, true, false, true, false, false])
        let five = HourMark.marks(
            for: madeHours(from: start, count: 5) { madeHour($1, temperature: day[$0]) },
            timeZone: zone.timeZone, now: start) { "\(Int($0.temperature.rounded()))°" }
        #expect(five.map(\.showsFigure) == [true, true, false, false, false])
    }

    @Test func longFiguresPushOutTheirNeighbours() {
        // All figures are long, so every other one stands.
        #expect(figured([-11, -12, -13, -14, -15]) == [0, 2, 4])
        // Short figures stand side by side.
        #expect(figured([1, 2, 3, 4, 5]) == [0, 1, 2, 3, 4])
    }

    @Test func theWarmestAndColdestNeverGiveWay() {
        // Coldest at index 3 and warmest at 4 stand together, their neighbours do not.
        #expect(figured([-12, -13, -14, -20, -10, -15, -16]) == [0, 3, 4, 6])
    }

    /// The hours that carry a figure when every figure reads the same, so that only the other rules show one.
    private func figuredAlike(_ hours: [HourForecast], now: Date) -> [Int] {
        HourMark.marks(for: hours, timeZone: zone.timeZone, now: now) { _ in "1°" }
            .enumerated().filter(\.element.showsFigure).map(\.offset)
    }

    @Test func everyLocalDayHasItsOwnWarmestAndColdest() throws {
        // Six hours of 10 June from 18:00, then six of the 11th.
        let temperatures: [Double] = [10, 10, 12, 9, 10, 10, 10, 10, 11, 8, 10, 10]
        let evening = try zone.at(6, 10, 18)
        let hours = madeHours(from: evening, count: 12) { madeHour($1, temperature: temperatures[$0]) }
        #expect(figuredAlike(hours, now: evening) == [0, 2, 3, 8, 9])
    }

    @Test func aRunCarriedOverFromTheDayBeforeDoesNotBegin() throws {
        // The 11th starts as warm as the 10th ends, and is as warm again at 03:00.
        let temperatures: [Double] = [10, 10, 10, 10, 10, 15, 15, 12, 12, 15, 11, 12]
        let evening = try zone.at(6, 10, 18)
        let hours = madeHours(from: evening, count: 12) { madeHour($1, temperature: temperatures[$0]) }
        #expect(figuredAlike(hours, now: evening) == [0, 5, 9, 10])
    }

    @Test func sixHoursAreCountedInTimeAndNotInEntries() {
        var hours = madeHours(from: start, count: 9)
        hours.removeSubrange(4...5)
        // The fifth entry starts six hours after the first.
        #expect(figuredAlike(hours, now: start) == [0, 4])
    }

    @Test func aShortFigureGivesWayToALongOneAfterIt() {
        #expect(figured([-7, -8, -9, -10, -9]) == [0, 1, 3])
    }

    /// Without its short neighbour the long figure would only repeat the one before, and the change would be lost.
    @Test func aShortFigureStaysWhenTheLongOneAfterItIsNoNews() {
        #expect(figured([-10, -10, -9, -10]) == [0, 2])
        #expect(figured([-10, -10, -9, -10, -10]) == [0, 2, 4])
        // Six hours after the first the long one is due again. The coldest is the first, the warmest the last.
        #expect(figured([-10, -10, -10, -10, -10, -9, -10, -10, -8]) == [0, 6, 8])
    }

    /// Every strip of five hours from these figures, too few for a warmest and a coldest.
    @Test func noFigureRepeatsTheOneBeforeIt() {
        let choices: [Double] = [-8, -9, -10, -11]
        for number in 0..<1024 {
            let strip = (0..<5).map { choices[(number >> (2 * $0)) % 4] }
            let shown = figured(strip).map { strip[$0] }
            #expect(zip(shown, shown.dropFirst()).allSatisfy { $0 != $1 }, "\(strip)")
        }
    }

    @Test func theRunningHourKeepsItsFigure() {
        #expect(figured([-9, -10]) == [0])
        #expect(figured([-9, -10, -11]) == [0, 2])
        // Even beside the coldest of the day, which keeps its own.
        #expect(figured([-9, -20, -9, -8, -8, -8]) == [0, 1, 3])
    }

    @Test func aShortFigureGivesWayToALongOneBeforeIt() {
        #expect(figured([-7, -8, -10, -9, -8]) == [0, 2, 4])
    }

    @Test func pastHoursAreLeftOut() throws {
        let hours = madeHours(from: start, count: 4)
        let now = try zone.at(6, 10, 10, 30)
        let result = HourMark.marks(for: hours.reversed() + hours, timeZone: zone.timeZone, now: now) { _ in "10°" }
        #expect(result.map(\.date) == [try zone.at(6, 10, 10), try zone.at(6, 10, 11), try zone.at(6, 10, 12)])
        #expect(result.map(\.showsFigure) == [true, false, false])
    }
}
