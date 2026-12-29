import Foundation

/// A drive along a road. Another time of leaving changes nothing but the times, so nothing has to be asked again.
///
/// The service tells only how long the whole road takes, so every part of it is taken to be equally fast.
public struct RoadTrip: Sendable, Hashable {
    public let road: Road
    /// In the order of the road, the start and the end among them.
    public let stops: [RoadStop]
    public var leaving: Date

    public init(road: Road, stops: [RoadStop], leaving: Date) {
        self.road = road
        self.stops = stops
        self.leaving = leaving
    }

    public func arrival(at share: Double) -> Date {
        leaving.addingTimeInterval(share * road.duration)
    }

    /// The latest time of leaving with which every stop is reached within the hours of its forecast, or `nil` when
    /// no stop has any. A stop without weather does not count.
    public func latestLeaving(_ forecasts: [RoadStop.ID: Forecast], at now: Date) -> Date? {
        stops.compactMap { stop in
            // The start of the last hour, as the moment of its end is no longer in it.
            forecasts[stop.id]?.validHours(at: now)?.map(\.date).max()?
                .addingTimeInterval(-stop.share * road.duration)
        }.min()
    }

    /// The part of the road that a stop speaks for: halfway to the one before and to the one after.
    public func stretch(of stop: RoadStop) -> ClosedRange<Double> {
        let before = stops.last { $0.share < stop.share }
        let after = stops.first { $0.share > stop.share }
        return (before.map { ($0.share + stop.share) / 2 } ?? 0)...(after.map { (stop.share + $0.share) / 2 } ?? 1)
    }

    /// When one is at a stop, by the clock there. An estimate, so in steps of five minutes as in the summary.
    public func time(at stop: RoadStop, _ format: WeatherFormat) -> String {
        ClockTime(
            arrival(at: stop.share).roughly, locale: format.locale, timeZone: stop.timeZone).text
    }
}

extension Date {
    /// Rounded to five minutes, for a time that is only an estimate.
    var roughly: Date {
        let step: TimeInterval = 5 * 60
        return Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / step).rounded() * step)
    }
}

extension Forecast {
    /// The hours, unless they have expired.
    func validHours(at now: Date) -> [HourForecast]? { hasHours(at: now) ? hours?.value : nil }
}
