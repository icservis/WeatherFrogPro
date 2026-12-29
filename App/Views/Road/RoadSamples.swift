#if DEBUG
import Foundation
import WeatherFrogKit

/// Three made-up drives. Their roads are drawn by arithmetic between towns, none is the road of a map service, and
/// their weather is that of the chosen drawing at any hour one leaves. Also for the tests, whose build has no sample
/// weather.
enum RoadSamples {
    enum Length: String, CaseIterable {
        case short, normal, long
    }

    /// What is known of the weather on the way.
    enum Weather: String, CaseIterable {
        case known
        /// Asked for, and no answer yet.
        case coming
        /// One stop without an answer, the last beyond the forecast, and none with an answer.
        case partly, tooFar, failed
        /// Known, with two official warnings.
        case warned
    }

    /// The evening before the drive.
    static let now = date(day: 29, hour: 17, minute: 20)
    static let leaving = date(day: 30, hour: 8, minute: 0)

    /// - Parameter read: the stop that is read, or the worst one of the drawing.
    static func drive(
        _ length: Length = .normal, _ weather: Weather = .known, read: RoadStop.ID? = nil,
        leaving: Date = RoadSamples.leaving
    ) -> RoadDrive? {
        let way = Way.of(length)
        guard let first = way.places.first, let last = way.places.last,
              let from = Place(town: first.town), let to = Place(town: last.town),
              let road = Road(
                track: track(way.places.map(\.town)), length: way.kilometers * 1000, duration: way.minutes * 60)
        else { return nil }
        let stops = way.places.enumerated().compactMap { index, place -> RoadStop? in
            let point = road.point(at: place.minutes / way.minutes)
            guard let coordinate = Coordinate(latitude: point.latitude, longitude: point.longitude) else { return nil }
            return RoadStop(
                id: index, name: index == 0 ? .start : index == way.places.count - 1 ? .end : .town(place.town),
                share: point.share, coordinate: coordinate,
                timeZone: TimeZone(identifier: place.town.timeZoneIdentifier) ?? .gmt)
        }
        let trip = RoadTrip(road: road, stops: stops, leaving: leaving)
        let missing: Set<Int> = switch weather {
        case .known, .warned: []
        case .coming, .failed: Set(stops.indices)
        case .partly: [stops.count / 2 + 1]
        case .tooFar: [stops.count - 1]
        }
        var forecasts: [RoadStop.ID: Forecast] = [:]
        for stop in stops where !missing.contains(stop.id) {
            forecasts[stop.id] = way.places[stop.id].sky.forecast(at: stop, hasWarnings: weather == .warned)
        }
        let readings = trip.readings(forecasts, at: now)
        let known = Dictionary(uniqueKeysWithValues: readings.map { ($0.id, $0) })
        let instead: RoadDrive.Weather = switch weather {
        case .tooFar: .tooFar
        case .failed: .failed(.offline)
        case .partly: .failed(.unavailable(detail: "sample"))
        case .known, .coming, .warned: .onItsWay
        }
        return RoadDrive(
            from: from, to: to, trip: trip,
            stops: stops.map { stop in
                RoadDrive.Stop(
                    stop: stop, arrival: trip.arrival(at: stop.share),
                    weather: known[stop.id].map(RoadDrive.Weather.known) ?? instead)
            },
            read: read.flatMap { stops.indices.contains($0) ? $0 : nil } ?? (length == .short ? 1 : 2),
            summary: weather == .coming ? nil : RoadSummary(trip: trip, readings: readings),
            warnings: trip.warnings(forecasts, at: now),
            leaving: now...now.addingTimeInterval(9 * 86400 - way.minutes * 60))
    }

    /// Where the person is, and the places of their list, as drawn.
    static var here: Place? {
        Town.prague.coordinate.map { Place(kind: .here(near: .prague), coordinate: $0) }
    }
    static var places: [Place] {
        [Town.zell, .brno, .split].compactMap(Place.init(town:))
    }

    /// Bends as soft as a road has them, larger and smaller ones over each other, none of them at a town.
    private static func track(_ towns: [Town]) -> [(latitude: Double, longitude: Double)] {
        let steps = 60
        return zip(towns, towns.dropFirst()).enumerated().flatMap { index, leg in
            let (from, to) = leg
            let north = to.latitude - from.latitude, east = to.longitude - from.longitude
            return (index == 0 ? 0...steps : 1...steps).map { step in
                let part = Double(step) / Double(steps), turn = index.isMultiple(of: 2) ? 1.0 : -1.0
                let side = turn * 0.07 * sin(.pi * part) + 0.028 * sin(3 * .pi * part)
                    + 0.012 * sin(9 * .pi * part) * sin(.pi * part)
                return (
                    latitude: from.latitude + north * part - east * side * 0.6,
                    longitude: from.longitude + east * part + north * side * 1.6)
            }
        }
    }

    private static func date(day: Int, hour: Int, minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague") ?? .gmt
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute)) ?? .now
    }
}

/// A stop of a drawing: when one is there, and what the weather is.
private struct SampleStop {
    let town: Town
    let minutes: Double
    let sky: SampleSky

    init(_ town: Town, _ minutes: Double, _ condition: WeatherCondition, _ celsius: Double) {
        (self.town, self.minutes, sky) = (town, minutes, SampleSky(condition: condition, celsius: celsius))
    }
}

private struct Way {
    let kilometers, minutes: Double
    let places: [SampleStop]

    static func of(_ length: RoadSamples.Length) -> Way {
        switch length {
        case .short:
            Way(kilometers: 210, minutes: 135, places: [
                SampleStop(.prague, 0, .cloudy, 4), SampleStop(.jihlava, 80, .snow, -1),
                SampleStop(.brno, 135, .partlyCloudy, 2),
            ])
        case .normal:
            Way(kilometers: 440, minutes: 295, places: [
                SampleStop(.prague, 0, .cloudy, 4), SampleStop(.tabor, 55, .fog, 1),
                SampleStop(.budejovice, 95, .snow, -1), SampleStop(.linz, 160, .rain, 2),
                SampleStop(.salzburg, 240, .partlyCloudy, 5), SampleStop(.zell, 295, .clear, -3),
            ])
        case .long:
            Way(kilometers: 1020, minutes: 590, places: [
                SampleStop(.prague, 0, .cloudy, 4), SampleStop(.tabor, 52, .fog, 1),
                SampleStop(.budejovice, 85, .snow, -1), SampleStop(.linz, 140, .snow, -1),
                SampleStop(.liezen, 200, .rain, 2), SampleStop(.graz, 260, .rain, 3),
                SampleStop(.maribor, 300, .cloudy, 5), SampleStop(.zagreb, 360, .partlyCloudy, 7),
                SampleStop(.karlovac, 385, .clear, 8), SampleStop(.otocac, 445, .clear, 9),
                SampleStop(.posedarje, 505, .partlyCloudy, 10), SampleStop(.sibenik, 545, .clear, 12),
                SampleStop(.split, 590, .clear, 13),
            ])
        }
    }
}

/// The same weather in every hour.
private struct SampleSky {
    let condition: WeatherCondition
    let celsius: Double

    func forecast(at stop: RoadStop, hasWarnings: Bool) -> Forecast {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = stop.timeZone
        let first = calendar.startOfDay(for: RoadSamples.now)
        let hours = (0..<240).map { hour in
            let date = first.addingTimeInterval(Double(hour) * 3600)
            return self.hour(date, isDaylight: (8..<16).contains(calendar.component(.hour, from: date)))
        }
        let expires = RoadSamples.now.addingTimeInterval(3600)
        let report = WarningReport(coverage: .available, warnings: hasWarnings ? Self.warnings(stop.id) : [])
        return Forecast(
            place: stop.coordinate, fetchedAt: RoadSamples.now, current: nil,
            hours: Expiring(hours, expires: expires), days: nil, warnings: Expiring(report, expires: expires))
    }

    private func hour(_ date: Date, isDaylight: Bool) -> HourForecast {
        let amount: Double = condition == .snow ? 1.6 : condition == .rain ? 1.8 : 0
        let symbol = switch condition {
        case .fog: "cloud.fog"
        case .snow: "cloud.snow"
        case .rain: "cloud.rain"
        case .partlyCloudy: isDaylight ? "cloud.sun" : "cloud.moon"
        case .clear: isDaylight ? "sun.max" : "moon.stars"
        default: "cloud"
        }
        return HourForecast(
            date: date, condition: condition, symbolName: symbol, isDaylight: isDaylight, temperature: celsius,
            feelsLike: celsius - 2, dewPoint: celsius - 1,
            precipitation: condition == .snow ? .snow : condition == .rain ? .rain : .none,
            precipitationChance: amount > 0 ? 0.9 : 0, precipitationAmount: amount,
            snowfall: condition == .snow ? 16 : 0, humidity: 0.9, pressure: 1012,
            cloudCover: condition == .clear ? 0 : condition == .partlyCloudy ? 0.48 : 1,
            visibility: condition == .fog ? 300 : 20_000, uvIndex: 0, wind: Wind(speed: 5, gust: nil, direction: 270))
    }

    /// One for the second and the third stop, another for the third alone.
    private static func warnings(_ stop: RoadStop.ID) -> [OfficialWarning] {
        [
            ("Sample: snow and ice on the roads", OfficialWarning.Severity.severe, 1...2),
            ("Sample: dense fog", .minor, 2...2),
        ].enumerated().compactMap { index, warning in
            guard warning.2.contains(stop), let page = URL(string: "https://example.com/road-\(index + 1)") else {
                return nil
            }
            return OfficialWarning(
                agency: "Sample Weather Service", summary: warning.0, region: "Sample region", severity: warning.1,
                detailsURL: page)
        }
    }
}

/// About where the towns are, and no more of them than a drive tells.
extension Town {
    fileprivate static let prague = made(0, "Prague", "Praha", "CZ", 50.09, 14.42)
    fileprivate static let tabor = made(1, "Tábor", nil, "CZ", 49.41, 14.66)
    fileprivate static let budejovice = made(2, "České Budějovice", nil, "CZ", 48.97, 14.47)
    fileprivate static let linz = made(3, "Linz", "Linec", "AT", 48.31, 14.29)
    fileprivate static let salzburg = made(4, "Salzburg", "Salcburk", "AT", 47.80, 13.04)
    fileprivate static let zell = made(5, "Zell am See", nil, "AT", 47.32, 12.79)
    fileprivate static let jihlava = made(6, "Jihlava", nil, "CZ", 49.40, 15.59)
    fileprivate static let brno = made(7, "Brno", nil, "CZ", 49.20, 16.61)
    fileprivate static let liezen = made(8, "Liezen", nil, "AT", 47.57, 14.24)
    fileprivate static let graz = made(9, "Graz", "Štýrský Hradec", "AT", 47.07, 15.44)
    fileprivate static let maribor = made(10, "Maribor", nil, "SI", 46.55, 15.65)
    fileprivate static let zagreb = made(11, "Zagreb", "Záhřeb", "HR", 45.81, 15.98)
    fileprivate static let karlovac = made(12, "Karlovac", nil, "HR", 45.49, 15.55)
    fileprivate static let otocac = made(13, "Otočac", nil, "HR", 44.87, 15.24)
    fileprivate static let posedarje = made(14, "Posedarje", nil, "HR", 44.21, 15.48)
    fileprivate static let sibenik = made(15, "Šibenik", nil, "HR", 43.73, 15.90)
    fileprivate static let split = made(16, "Split", nil, "HR", 43.51, 16.44)

    private static func made(
        _ index: Int, _ name: String, _ czechName: String?, _ country: String, _ latitude: Double, _ longitude: Double
    ) -> Town {
        let zone = switch country {
        case "AT": "Europe/Vienna"
        case "SI": "Europe/Ljubljana"
        case "HR": "Europe/Zagreb"
        default: "Europe/Prague"
        }
        return Town(
            id: 9_100_000 + index, name: name, czechName: czechName, region: nil, czechRegion: nil,
            countryCode: country, latitude: latitude, longitude: longitude, timeZoneIdentifier: zone, population: 1)
    }
}
#endif
