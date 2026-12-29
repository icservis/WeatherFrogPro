import Foundation

/// The weather at one stop at the moment one is there.
public struct RoadReading: Sendable, Hashable, Identifiable {
    public let stop: RoadStop
    /// When one is there, to the second. It is an estimate.
    public let date: Date
    /// The hour of the forecast that holds this moment, as the service gave it.
    public let hour: HourForecast
    public let hazard: RoadHazard

    public var id: RoadStop.ID { stop.id }

    /// The hour with the sign and the name to show: no rain beside a road that is called dry. As `signedHours`, but
    /// by the bar of `hazard`. The numbers stay those of the service.
    public var signedHour: HourForecast {
        hazard == .dry && Falling(hour.condition) != .none ? hour.lookingDry : hour
    }

    /// The sky to paint for it.
    public func skyWeather(_ format: WeatherFormat) -> SkyWeather {
        SkyWeather(hour, at: date, place: stop.coordinate, format: format)
    }
}

/// An official warning and the stops it was given for, in the order of the road.
public struct RoadWarning: Sendable, Hashable, Identifiable {
    public let warning: OfficialWarning
    public let stops: [RoadStop.ID]

    public var id: OfficialWarning { warning }
}

extension RoadTrip {
    /// One for each stop whose forecast has not expired and reaches to the moment one is there.
    public func readings(_ forecasts: [RoadStop.ID: Forecast], at now: Date) -> [RoadReading] {
        stops.compactMap { stop in
            let date = arrival(at: stop.share)
            guard let hour = forecasts[stop.id]?.validHours(at: now)?.hour(containing: date) else { return nil }
            return RoadReading(stop: stop, date: date, hour: hour, hazard: RoadHazard(hour))
        }
    }

    /// The warnings of all stops, each once, with the stops it was given for. Two that differ in anything are two, or
    /// a place would get the severity or the link of another one.
    /// They do not say for when they are, so they count whatever the time of leaving.
    public func warnings(_ forecasts: [RoadStop.ID: Forecast], at now: Date) -> [RoadWarning] {
        var found: [RoadWarning] = []
        for stop in stops {
            guard let report = forecasts[stop.id]?.warnings, !report.isExpired(at: now) else { continue }
            // Of the same one listed twice for a place the worse counts, as for the alerts.
            for warning in WeatherAlert.warnings(in: report.value, now: now).compactMap(\.warning) {
                if let index = found.firstIndex(where: { $0.warning == warning }) {
                    found[index] = RoadWarning(warning: warning, stops: found[index].stops + [stop.id])
                } else {
                    found.append(RoadWarning(warning: warning, stops: [stop.id]))
                }
            }
        }
        return found
    }
}
