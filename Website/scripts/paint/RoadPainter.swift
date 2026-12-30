import AppKit
import SwiftUI
import Testing
@testable import WeatherFrogKit

/// Paints the skies over the line of the website's drive with the app's own classes, and lets them say where the road,
/// its stops and their signs stand, and what the sentence about the drive is. `paint.sh` puts this file into a copy of
/// the app's tests. No window opens.
///
/// The weather is made up: `road.json`, by the clock of a day in March. The road is the one that the app's own drawings
/// have, by arithmetic between the towns. It is not the road of a map service.
@MainActor
struct RoadPainter {
    private struct Way: Decodable {
        struct Town: Decodable {
            let name, czech, country: String
            let at: [Double]
            let minutes, wind: Double
            /// The clock of the first of the hours.
            let from: Int
            /// The weather, the temperature and what falls.
            let hours: [String]
        }

        let kilometers, minutes: Double
        let towns: [Town]
    }

    private let zone = TimeZone(identifier: "Europe/Prague")!
    private var out: URL { URL(filePath: ProcessInfo.processInfo.environment["PAINT_OUT"]!) }
    private var weather: URL { URL(filePath: ProcessInfo.processInfo.environment["PAINT_ROAD"]!) }
    private let languages = ["en": Locale(identifier: "en_GB"), "cs": Locale(identifier: "cs_CZ")]

    /// The page has nothing beside the clock of a phone.
    private let phone = RoadStage(size: CGSize(width: 402, height: 858), safeTop: 0, safeBottom: 0)
    private let wide = RoadStage(size: CGSize(width: 1168, height: 730), safeTop: 0, safeBottom: 0)
    /// The widest sheet of the page. On a narrower one a sky is cut at its side.
    private let widest: CGFloat = 460

    private func date(_ hour: Double) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 3, day: 24))!.addingTimeInterval(hour * 3600)
    }

    private func hour(_ text: String, _ clock: Int, wind: Double) throws -> HourForecast {
        let parts = text.split(separator: " ")
        let condition = try #require(WeatherCondition(rawValue: String(parts[0])))
        let celsius = try #require(Double(parts[1])), amount = parts.count > 2 ? Double(parts[2])! : 0
        let isDaylight = (6..<18).contains(clock)
        let symbol = switch condition {
        case .fog: "cloud.fog"
        case .snow: "cloud.snow"
        case .rain: "cloud.rain"
        case .partlyCloudy: isDaylight ? "cloud.sun" : "cloud.moon"
        case .clear: isDaylight ? "sun.max" : "moon.stars"
        default: "cloud"
        }
        return HourForecast(
            date: date(Double(clock)), condition: condition, symbolName: symbol, isDaylight: isDaylight,
            temperature: celsius, feelsLike: celsius - 2, dewPoint: celsius - 1,
            precipitation: condition == .snow ? .snow : condition == .rain ? .rain : .none,
            precipitationChance: amount > 0 ? 0.9 : 0, precipitationAmount: amount,
            snowfall: condition == .snow ? 10 * amount : 0, humidity: 0.9, pressure: 1012,
            cloudCover: condition == .clear ? 0 : condition == .partlyCloudy ? 0.48 : 1,
            visibility: condition == .fog ? 300 : 20_000, uvIndex: 0,
            wind: Wind(speed: wind, gust: nil, direction: 270))
    }

    @Test func paint() throws {
        let way = try JSONDecoder().decode(Way.self, from: Data(contentsOf: weather))
        let towns = way.towns.enumerated().map { index, town in
            Town(
                id: 9_100_000 + index, name: town.name, czechName: town.czech, region: nil, czechRegion: nil,
                countryCode: town.country, latitude: town.at[0], longitude: town.at[1],
                timeZoneIdentifier: "Europe/Prague", population: 1)
        }
        let road = try #require(Road(
            track: RoadSamples.track(towns), length: way.kilometers * 1000, duration: way.minutes * 60))
        let stops = try way.towns.enumerated().map { index, town in
            let point = road.point(at: town.minutes / way.minutes)
            return RoadStop(
                id: index, name: index == 0 ? .start : index == towns.count - 1 ? .end : .town(towns[index]),
                share: point.share,
                coordinate: try #require(Coordinate(latitude: point.latitude, longitude: point.longitude)),
                timeZone: zone)
        }
        let hours = try way.towns.map { town in
            try town.hours.enumerated().map { try hour($1, town.from + $0, wind: town.wind) }
        }
        let forecasts = Dictionary(uniqueKeysWithValues: stops.map { stop in
            (stop.id, Forecast(
                place: stop.coordinate, fetchedAt: date(0), current: nil,
                hours: Expiring(hours[stop.id], expires: date(1)), days: nil, warnings: nil))
        })
        let (from, to) = (try #require(Place(town: towns[0])), try #require(Place(town: towns[towns.count - 1])))
        func drive(_ leaving: Date, read: Int) -> RoadDrive {
            let trip = RoadTrip(road: road, stops: stops, leaving: leaving)
            let readings = trip.readings(forecasts, at: date(0))
            return RoadDrive(
                from: from, to: to, trip: trip,
                stops: stops.map { stop in
                    RoadDrive.Stop(
                        stop: stop, arrival: trip.arrival(at: stop.share),
                        weather: readings.first { $0.id == stop.id }.map(RoadDrive.Weather.known) ?? .tooFar)
                },
                read: read, summary: RoadSummary(trip: trip, readings: readings), warnings: [],
                leaving: date(5)...date(21))
        }

        // Every quarter of an hour that the app's slider has.
        let drives = (20...84).map { drive(date(Double($0) / 4), read: stops.count - 1) }
        for drive in drives { #expect(drive.stops.allSatisfy { $0.reading != nil }) }
        var stands: [String: Any] = [
            "shares": stops.map(\.share),
            "hours": hours.map { $0.map { hour in
                [
                    "condition": hour.condition.rawValue, "celsius": hour.temperature, "symbol": hour.symbolName,
                    "amount": hour.precipitationAmount, "hazard": "\(RoadHazard(hour))",
                    "isHot": SkyWeather(
                        hour, at: hour.date, place: stops[0].coordinate,
                        format: WeatherFormat(locale: languages["en"]!)).backdrop == .heat,
                ] as [String: Any]
            } },
            "sentences": languages.mapValues { locale in
                drives.map { $0.summary?.text(WeatherFormat(locale: locale)) ?? "" }
            },
            "colors": Dictionary(uniqueKeysWithValues: RoadHazard.allCases.map { ("\($0)", hex($0.color)) }),
        ]
        stands["themes"] = Dictionary(uniqueKeysWithValues: [false, true].map { isDark in
            let palette = Palette.road(isDark: isDark), sky = palette.onSkies(isHot: false)
            return (isDark ? "dark" : "light", [
                "paper": hex(palette.paper), "lit": hex(palette.lit), "ink": hex(palette.ink), "ink2": hex(palette.ink2),
                "blue": hex(palette.blue), "cloud": hex(palette.cloud), "sun": hex(palette.sun), "drop": hex(palette.drop),
                "moon": hex(palette.moon), "star": hex(palette.star), "cast": hex(palette.cast),
                "castOpacity": palette.castOpacity, "skyCloud": hex(sky.cloud), "skySun": hex(sky.sun),
                "skyDrop": hex(sky.drop), "skyMoon": hex(sky.moon), "skyStar": hex(sky.star),
            ] as [String: Any])
        })
        stands["phone"] = stand(phone, .up, drives)
        stands["wide"] = stand(wide, .low, drives)
        // For the page's own line to be compared with.
        let line = line(drives[12], 402)
        stands["line"] = [
            "leaving": 32, "width": 402, "heights": (0...200).map { line.y(atShare: Double($0) / 200) },
            "drops": line.stops.map { line.drop(at: line.point($0.share)) }, "low": line.low, "top": line.top,
        ]

        let pieces = RoadSkyPiece.all(of: self.line(drives[0], widest))
        stands["pieces"] = pieces.map { [$0.left, $0.right, $0.leftFade, $0.rightFade] }
        for isDark in [false, true] {
            for piece in pieces {
                let stop = stops[piece.stop]
                for (index, hour) in hours[piece.stop].enumerated() {
                    let weather = SkyWeather(
                        hour, at: hour.date.addingTimeInterval(1800), place: stop.coordinate,
                        format: WeatherFormat(locale: languages["en"]!))
                    let sky = SmallSky(
                        strip: weather, isDark: isDark, size: CGSize(width: piece.width, height: 196),
                        aside: SmallSky.aside(of: towns[piece.stop].name), words: .zero, number: .zero, isMirrored: false)
                    let picture = try #require(sky.picture(scale: 2).paint())
                    let data = try #require(NSBitmapImageRep(cgImage: picture).representation(using: .png, properties: [:]))
                    try data.write(to: out.appending(path: "sky-\(isDark ? "dark" : "light")-\(piece.stop)-\(index).png"))
                }
            }
        }
        let json = try JSONSerialization.data(withJSONObject: stands, options: [.prettyPrinted, .sortedKeys])
        try json.write(to: out.appending(path: "road.json"))
    }

    private func line(_ drive: RoadDrive, _ width: CGFloat) -> RoadLine {
        RoadLine(
            stops: drive.stops.map { .init(share: $0.stop.share, celsius: $0.reading?.hour.temperature) },
            size: CGSize(width: width, height: RoadStage.usualBand))
    }

    /// Where the road lies on the ground, and where the app would put the signs at every time of leaving.
    private func stand(_ stage: RoadStage, _ rest: RoadStage.Rest, _ drives: [RoadDrive]) -> [String: Any] {
        let road = drives[0].trip.road, isSmall = stage.hasSmallSigns(rest)
        let fit = RoadCamera.fit(road: road, here: nil, rest: rest, in: stage)
        let trace = RoadTrace(road, level: RoadTrace.level(fit))
        let stops = drives[0].stops
        // The way on the screen from the start: the page draws every piece of the road as a part of one line.
        func way(to share: Double) -> Double {
            let points = trace.points(in: 0...max(share, 0.000001)).map(fit.point)
            return zip(points, points.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        }
        let whole = way(to: 1)
        let format = WeatherFormat(locale: languages["en"]!)
        var signs: [[String: Any]] = []
        for (index, drive) in drives.enumerated() {
            for read in stops.indices {
                let drive = RoadDrive(
                    from: drive.from, to: drive.to, trip: drive.trip, stops: drive.stops, read: read,
                    summary: drive.summary, warnings: [], leaving: drive.leaving)
                let sizes = Dictionary(uniqueKeysWithValues: drive.stops.map { stop in
                    let digits = CGFloat(format.temperature(stop.reading!.hour.temperature).count)
                    let ring = stop.id == read ? 2 * RoadSigns.ring : 0
                    return (stop.id, isSmall
                        ? CGSize(width: 40 + 8 * digits + ring, height: 28 + ring)
                        : CGSize(width: 82 + 9 * digits + ring, height: 34 + ring))
                })
                let marks = RoadMarks(
                    RoadMarks.Question(
                        drive: drive, fit: fit, signs: sizes, stage: stage, rest: rest, isMirrored: false), trace: trace)
                signs.append(["leaving": 20 + index, "read": read, "signs": stops.map { stop -> [CGFloat] in
                    guard let sign = marks.signs[stop.id], let spot = marks.spots[stop.id] else { return [] }
                    return [sign.midX - spot.x, sign.midY - spot.y, sign.width]
                }])
            }
        }
        let world = fit.world(CGRect(origin: .zero, size: stage.size))
        let edge = stage.edge(rest)
        return [
            "size": [stage.size.width, stage.size.height], "edge": edge, "isSmall": isSmall,
            "sheet": [stage.sheet.minX, stage.sheet.width], "capsule": frame(stage.capsule),
            "frog": frame(stage.frog(edge: edge)), "frogHead": frame(stage.frogHead(edge: edge)),
            "map": frame(stage.map(edge: edge)), "world": frame(world), "start": fit.start,
            "road": trace.points.map { point in [fit.point(of: point).x, fit.point(of: point).y] },
            "spots": stops.map { stop in
                let spot = fit.point(of: road.point(at: stop.stop.share))
                return [spot.x, spot.y, way(to: stop.stop.share) / whole]
            },
            "borders": zip(stops, stops.dropFirst()).map { way(to: ($0.stop.share + $1.stop.share) / 2) / whole },
            "signs": signs,
        ]
    }

    private func frame(_ frame: CGRect) -> [CGFloat] { [frame.minX, frame.minY, frame.width, frame.height] }

    private func hex(_ color: LinearColor) -> String {
        "#" + [color.red, color.green, color.blue].map { light in
            let shown = light <= 0.0031308 ? 12.92 * light : 1.055 * pow(light, 1 / 2.4) - 0.055
            return String(format: "%02x", Int((min(1, max(0, shown)) * 255).rounded()))
        }.joined()
    }
}
