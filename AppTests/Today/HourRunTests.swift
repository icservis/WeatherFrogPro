import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct HourRunTests {
    private let start = Date(timeIntervalSince1970: 1_781_258_400) // 12 June 2026, 12:00 in Prague
    private let prague = TimeZone(identifier: "Europe/Prague")!

    private func made(_ date: Date, _ temperature: Double, rain: Double = 0) -> HourForecast {
        HourForecast(
            date: date, condition: .cloudy, symbolName: "cloud", isDaylight: true, temperature: temperature,
            feelsLike: temperature, dewPoint: temperature - 5, precipitation: rain > 0 ? .rain : .none,
            precipitationChance: rain > 0 ? 0.8 : 0, precipitationAmount: rain, snowfall: 0, humidity: 0.7,
            pressure: 1012, cloudCover: 0.5, visibility: 10_000, uvIndex: 2,
            wind: Wind(speed: 3, gust: nil, direction: 90))
    }

    private func run(
        _ temperatures: [Double], rain: [Int: Double] = [:], without missing: Set<Int> = [], from first: Date? = nil,
        isUnderWarning: Bool = false
    ) -> HourRun {
        let first = first ?? start
        let hours = temperatures.indices.filter { !missing.contains($0) }.map {
            made(first.addingTimeInterval(Double($0) * 3600), temperatures[$0], rain: rain[$0] ?? 0)
        }
        return HourRun(
            hours: hours, timeZone: prague, now: first.addingTimeInterval(600), isUnderWarning: isUnderWarning
        ) { "\(Int($0.temperature.rounded()))°" }
    }

    private func isWet(_ hour: HourForecast) -> Bool { hour.precipitationAmount > 0 }

    /// How much the line bends, with its first and last value going on beyond the ends.
    private func bend(_ line: [Double]) -> Double {
        guard let first = line.first, let last = line.last else { return 0 }
        let line = [first, first] + line + [last, last]
        return line.indices.dropFirst().dropLast().reduce(0) { sum, index in
            let bend = line[index - 1] - 2 * line[index] + line[index + 1]
            return sum + bend * bend
        }
    }

    private static let courses: [[Double]] = [
        course { 20 + 7 * sin($0 / 24 * 2 * .pi) + 0.4 * $0.truncatingRemainder(dividingBy: 3) },
        course { -40 + 90 * $0 / 71 },
        course { $0.truncatingRemainder(dividingBy: 2) == 0 ? -40 : 50 },
        course { _ in 12 },
        [3, 4],
        [-7],
    ]

    private static func course(_ temperature: (Double) -> Double) -> [Double] {
        (0..<72).map { temperature(Double($0)) }
    }

    @Test(arguments: courses)
    func everyHourStandsBetweenTheRimAndItsLabel(_ temperatures: [Double]) {
        for isUnderWarning in [false, true] {
            let run = run(temperatures, isUnderWarning: isUnderWarning)
            #expect(run.stops.count == temperatures.count)
            for (index, stop) in run.stops.enumerated() {
                #expect(stop.x == 38 + 50 * CGFloat(index))
                #expect(stop.y >= run.top - 0.01)
                // The figure under the line needs 33 points, the day's name 20.
                #expect(stop.y + 32 <= run.labels - 19)
            }
            #expect(run.width == 38 + 50 * CGFloat(temperatures.count - 1) + 40)
            #expect(run.dryHeight < run.wetHeight)
        }
    }

    @Test(arguments: courses)
    func theLineIsCalmerButNeverMoreThanHalfADegreeAway(_ temperatures: [Double]) {
        let line = HourRun.calmed(temperatures, starts: temperatures.indices.map { $0 == 0 })
        #expect(line.first == temperatures.first)
        for (calm, own) in zip(line, temperatures) { #expect(abs(calm - own) <= 0.5 + 1e-9) }
        #expect(bend(line) <= bend(temperatures) + 1e-9)
    }

    @Test func warmerHoursStandHigher() {
        let run = run([-40, 0, 50])
        #expect(run.stops[0].y > run.stops[1].y)
        #expect(run.stops[1].y > run.stops[2].y)
    }

    @Test func equalTemperaturesMakeAStraightLine() {
        let run = run(Array(repeating: 12, count: 72))
        #expect(Set(run.stops.map(\.y)).count == 1)
        #expect(run.line.boundingBoxOfPath.height < 0.001)
    }

    @Test func noHoursMakeAnEmptyStrip() {
        let run = run([])
        #expect(run.stops.isEmpty && run.days.isEmpty)
        #expect(run.line.isEmpty && run.ground.isEmpty)
        #expect(run.look(at: 3, isWet: isWet) == HourRun.Look())
        #expect(!run.isWetOnlyNow(isWet: isWet))
    }

    @Test func oneHourIsADot() {
        let run = run([-7])
        #expect(run.startsNow)
        #expect(run.line.currentPoint == CGPoint(x: 38, y: run.stops[0].y))
        #expect(run.look(at: 0, isWet: isWet).day != nil)
    }

    @Test func onlyThreeDaysAreShown() {
        #expect(run(Array(repeating: 12, count: 100)).stops.count == 72)
        // Also when some of them are missing.
        #expect(run(Array(repeating: 12, count: 100), without: [5, 6, 7]).stops.count == 69)
    }

    @Test func aMissingHourLeavesAGap() throws {
        let run = run(Array(repeating: 12, count: 12), without: [4, 5, 9])
        #expect(run.stops.map(\.x) == [0, 1, 2, 3, 6, 7, 8, 10, 11].map { 38 + 50 * CGFloat($0) })
        #expect(run.stops.indices.filter { run.stops[$0].isStart } == [0, 4, 7])
        // Neither the line nor the ground under it crosses the gap.
        #expect(pieces(run.line) == [38...188, 338...438, 538...588])
        #expect(pieces(run.ground) == [0...188, 338...438, 538...588])
    }

    @Test func aGapDoesNotBendTheHoursBesideIt() {
        let temperatures = [10, 11, 12, 13, 30, 31, 32, 33].map(Double.init)
        let starts = temperatures.indices.map { $0 == 0 || $0 == 4 }
        let line = HourRun.calmed(temperatures, starts: starts)
        #expect(line == HourRun.calmed(Array(temperatures[..<4]), starts: [true, false, false, false])
            + HourRun.calmed(Array(temperatures[4...]), starts: [true, false, false, false]))
    }

    @Test func aMissingRunningHourIsNotNow() {
        let hours = [made(start.addingTimeInterval(7200), 10), made(start.addingTimeInterval(10800), 11)]
        let run = HourRun(hours: hours, timeZone: prague, now: start) { _ in "10°" }
        #expect(!run.startsNow)
        #expect(run.stops.first?.x == 38)
    }

    /// The nights in which the clocks change, from 22:00 on.
    @Test(arguments: [(1_774_731_600.0, 23), (1_792_872_000.0, 25)])
    func aDayHasAsManyColumnsAsHours(_ evening: Double, _ length: Int) throws {
        let run = run(Array(repeating: 12, count: 60), from: Date(timeIntervalSince1970: evening))
        let day = try #require(run.days.dropFirst().first)
        #expect(run.days[0].stops == 0..<2)
        #expect(day.stops.count == length)
        // No hour is a gap or stands on another one.
        #expect(run.stops.filter(\.isStart).count == 1)
        #expect(zip(run.stops, run.stops.dropFirst()).allSatisfy { $1.x - $0.x == 50 })
    }

    // MARK: Rain

    @Test func rainHangsAsLongAsItsMillimetres() {
        let run = run(Array(repeating: 12, count: 12), rain: [2: 0.05, 3: 2, 4: 4])
        #expect(run.drop(4) == run.rainRoom)
        #expect(run.drop(2) == run.rainRoom / 2)
        #expect(run.drop(0.05) == 8)
        // A drizzle alone does not fill the room.
        #expect(self.run([12, 12], rain: [1: 0.9]).drop(0.9) == run.rainRoom / 2)
    }

    @Test func rainOpensItsRoomSixHoursAhead() {
        let run = run(Array(repeating: 12, count: 72), rain: [10: 1])
        #expect((0..<20).map { run.look(at: $0, isWet: isWet).hasRain } == (0..<20).map { (4...9).contains($0) })
    }

    @Test func rainOfThisHourAloneOpensNoRoom() {
        let alone = run(Array(repeating: 12, count: 72), rain: [0: 1, 9: 1])
        #expect(alone.isWetOnlyNow(isWet: isWet))
        #expect(!alone.look(at: 0, isWet: isWet).hasRain)
        #expect(!run(Array(repeating: 12, count: 72), rain: [0: 1, 6: 1]).isWetOnlyNow(isWet: isWet))
        #expect(!run(Array(repeating: 12, count: 72), rain: [6: 1]).isWetOnlyNow(isWet: isWet))
    }

    // MARK: Swiping

    @Test func theDayInViewIsTheOneOfTheFirstHour() {
        let run = run(Array(repeating: 12, count: 72))
        // From 12:00 on, midnight is twelve hours away.
        #expect(run.look(at: 11, isWet: isWet).day == run.days[0].date)
        #expect(run.look(at: 12, isWet: isWet).day == run.days[1].date)
        // Pulled beyond either end.
        #expect(run.look(at: -3, isWet: isWet).day == run.days[0].date)
        #expect(run.look(at: 90, isWet: isWet).day == run.days.last?.date)
    }

    @Test func aDayIsShownFromItsMorningOrFromBeforeItsRain() {
        let dry = run(Array(repeating: 12, count: 72))
        #expect(dry.offset(showing: dry.days[0].date, timeZone: prague, isWet: isWet) == 0)
        #expect(dry.offset(showing: dry.days[1].date, timeZone: prague, isWet: isWet) == HourRun.column * 18)
        // Rain at 10:00 and at midnight of the next day.
        let wet = run(Array(repeating: 12, count: 72), rain: [22: 1, 36: 1])
        #expect(wet.offset(showing: wet.days[1].date, timeZone: prague, isWet: isWet) == HourRun.column * 21)
        #expect(wet.offset(showing: wet.days[2].date, timeZone: prague, isWet: isWet) == HourRun.column * 36)
        // A day without hours.
        #expect(dry.offset(showing: start.addingTimeInterval(864_000), timeZone: prague, isWet: isWet) == 0)
    }

    /// From where to where each unbroken part of a path reaches.
    private func pieces(_ path: CGPath) -> [ClosedRange<CGFloat>] {
        var result: [ClosedRange<CGFloat>] = []
        path.applyWithBlock { element in
            let element = element.pointee
            let count = switch element.type {
            case .moveToPoint, .addLineToPoint: 1
            case .addQuadCurveToPoint: 2
            case .addCurveToPoint: 3
            default: 0
            }
            guard count > 0 else { return }
            let x = element.points[count - 1].x
            if element.type == .moveToPoint {
                result.append(x...x)
            } else if let last = result.popLast() {
                result.append(min(last.lowerBound, x)...max(last.upperBound, x))
            }
        }
        return result
    }

    /// In the first hour of a day the strip ends just before the fourth one, although that begins within 72 hours
    /// from now.
    @Test(arguments: [20, 59, 61, 700])
    func onlyDaysOfTheStripAreOfferedHourByHour(minutes: Int) throws {
        let midnight = Date(timeIntervalSince1970: 1_781_215_200) // 12 June 2026 in Prague
        let hours = (0..<240).map { made(midnight.addingTimeInterval(Double($0) * 3600), 20) }
        let now = midnight.addingTimeInterval(Double(minutes) * 60)
        let run = HourRun(hours: hours, timeZone: prague, now: now) { "\($0.temperature)" }
        let end = HourRun.end(for: hours, now: now)
        for day in 0..<10 {
            let start = midnight.addingTimeInterval(Double(day) * 24 * 3600)
            let isOffered = DayPart.hours(of: start, in: hours, timeZone: prague, now: now).contains { $0.date < end }
            #expect(isOffered == run.days.contains { $0.date == start })
        }
    }

    /// The strip comes back to its hour, in a gap to the next one there is.
    @Test func theStripFindsItsHourAgain() throws {
        let hours = Self.course { _ in 12 }
        let run = run(hours, without: [30, 31])
        #expect(run.hour(at: 0) == nil)
        for column in [1, 29, 32, 71] {
            #expect(run.column(of: try #require(run.hour(at: column))) == column)
        }
        #expect(run.column(of: try #require(run.hour(at: 30))) == 32)
        // An hour later everything stands one hour further on, and what is over is gone.
        let later = self.run(hours, from: start.addingTimeInterval(3600))
        #expect(later.column(of: try #require(run.hour(at: 5))) == 4)
        #expect(later.column(of: start) == 0)
    }
}
