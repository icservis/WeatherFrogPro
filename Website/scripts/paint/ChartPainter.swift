import AppKit
import SwiftUI
import Testing
import WeatherFrogKit

/// Paints the pictures under the chart of the website with the app's own classes, and says where everything on them
/// stands. `paint.sh` puts this file into a copy of the app's tests. No window opens.
///
/// The weather is made up: `chart.json`, 72 hours from a Thursday in June, 15:00, in Prague.
@MainActor
struct ChartPainter {
    private struct Hour: Decodable {
        let celsius, rain, wind, gust, from: Double
        let condition: WeatherCondition
    }

    private let zone = TimeZone(identifier: "Europe/Prague")!
    private let place = Coordinate(latitude: 50.0755, longitude: 14.4378)!
    private var out: URL { URL(filePath: ProcessInfo.processInfo.environment["PAINT_OUT"]!) }
    private var weather: URL { URL(filePath: ProcessInfo.processInfo.environment["PAINT_CHART"]!) }

    private func date(_ day: Int, _ hour: Double) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let midnight = calendar.date(from: DateComponents(year: 2026, month: 6, day: 18 + day))!
        return midnight.addingTimeInterval(hour * 3600)
    }

    private func symbol(_ condition: WeatherCondition, isDaylight: Bool) -> String {
        switch condition {
        case .clear, .mostlyClear: isDaylight ? "sun.max" : "moon.stars"
        case .partlyCloudy: isDaylight ? "cloud.sun" : "cloud.moon"
        case .drizzle, .rain, .heavyRain: "cloud.rain"
        default: "cloud"
        }
    }

    @Test func paint() throws {
        let start = date(0, 15)
        let hours = try JSONDecoder().decode([Hour].self, from: Data(contentsOf: weather)).enumerated().map { index, hour in
            let date = start.addingTimeInterval(Double(index) * 3600)
            let clock = (15 + index) % 24
            let isDaylight = (5..<21).contains(clock)
            return HourForecast(
                date: date, condition: hour.condition, symbolName: symbol(hour.condition, isDaylight: isDaylight),
                isDaylight: isDaylight, temperature: hour.celsius, feelsLike: hour.celsius, dewPoint: 9,
                precipitation: hour.rain > 0 ? .rain : .none, precipitationChance: hour.rain > 0 ? 0.8 : 0,
                precipitationAmount: hour.rain, snowfall: 0, humidity: 0.6, pressure: 1015,
                cloudCover: hour.rain > 0 ? 1 : 0.3, visibility: 20_000, uvIndex: 3,
                wind: Wind(speed: hour.wind, gust: hour.gust, direction: hour.from))
        }
        let days = (0..<4).map { day in
            DayForecast(
                date: date(day, 0), condition: .clear, symbolName: "sun.max", high: 25, low: 14, precipitation: .none,
                precipitationChance: 0, precipitationAmount: 0, snowfall: 0, uvIndex: 5,
                wind: Wind(speed: 3, gust: nil, direction: 200),
                sun: SunTimes(
                    dawn: date(day, 4.2), sunrise: date(day, 4.9), noon: date(day, 13.05), sunset: date(day, 21.2),
                    dusk: date(day, 21.9)))
        }
        let meteogram = try #require(Meteogram(hours: hours, days: days, timeZone: zone, now: start))
        let backdrop = Backdrop(
            condition: hours[0].condition, temperature: hours[0].temperature, isDaylight: true)

        let window = WideStage(size: CGSize(width: 1168, height: 730), hasPlacesOpen: false, isMac: false)
        let wide = GraphStage(window, typeSize: .large)
        let phone = HourStage(
            window: CGSize(width: 390, height: 764), safe: HourStage.Safe(), typeSize: .large, last: 71,
            hasLabel: false)

        func layout(_ stage: GraphStage, isDark: Bool, _ language: String) -> GraphLayout {
            let isCzech = language == "cs_CZ"
            return GraphLayout(
                meteogram: meteogram, place: place, days: days, backdrop: backdrop, isDark: isDark, stage: stage,
                title: isCzech ? "Ukázka" : "An example", format: WeatherFormat(locale: Locale(identifier: language)),
                timeZone: zone, now: start,
                words: GraphLayout.Words(now: isCzech ? "Teď" : "Now", today: isCzech ? "Dnes" : "Today"))
        }

        var stands: [String: Any] = [:]
        for (name, stage, width, foot) in [
            ("wide", wide, wide.size.width, wide.credit + 10),
            ("phone", phone.graph, phone.graph.size.width + phone.graph.reach, phone.shelf! + Stage.corner),
        ] {
            var themes: [String: Any] = [:]
            for isDark in [false, true] {
                let (theme, own) = (isDark ? "dark" : "light", layout(stage, isDark: isDark, "en_GB"))
                let palette = Palette(backdrop, isDark: isDark)
                let size = CGSize(width: width, height: foot)
                try save(
                    ground(own, palette, size, hours: name == "phone" ? phone : nil), size, "\(name)-\(theme)-ground")
                try save(canvas(own, palette, size) { $0.line(in: $1) }, size, "\(name)-\(theme)-line")
                var look = look(own, palette)
                if name == "wide" {
                    look["en"] = names(own)
                    look["cs"] = names(layout(stage, isDark: isDark, "cs_CZ"))
                }
                themes[theme] = look
            }
            stands[name] = stand(layout(stage, isDark: false, "en_GB")).merging(
                ["width": width, "height": foot, "themes": themes]) { $1 }
        }
        stands["readout"] = readout(phone)
        stands["days"] = Dictionary(uniqueKeysWithValues: ["en_GB", "cs_CZ"].map { language in
            let names = HourNames(
                layout: layout(phone.graph, isDark: false, language), stage: phone, meteogram: meteogram, days: days,
                place: CGRect(x: 16, y: 32, width: 120, height: 28), view: 20...370,
                format: WeatherFormat(locale: Locale(identifier: language)), timeZone: zone,
                today: language == "cs_CZ" ? "Dnes" : "Today")
            return (language, names.days.map { day in
                [
                    "text": day.label.text, "from": day.light.lowerBound, "to": day.light.upperBound,
                    "inks": Set(day.inks.map { hex($0.color) + ($0.shade == nil ? "" : " with a shade") }).sorted(),
                ] as [String: Any]
            })
        })
        stands["reading"] = wide.reading(below: layout(wide, isDark: false, "en_GB").spots[0].point.y)

        // With room for the blur on every side.
        let frog = CGSize(width: 320, height: 320 * Stage.frogPicture.height / Stage.frogPicture.width)
        try save(
            EdgeFrogShadow(isAwake: true, size: frog, palette: Palette(.sun, isDark: true)).opacity(1 / 0.8).padding(10),
            CGSize(width: frog.width + 20, height: frog.height + 20), "frog-shadow", scale: 1)

        let json = try JSONSerialization.data(withJSONObject: stands, options: [.prettyPrinted, .sortedKeys])
        try json.write(to: out.appending(path: "stands.json"))
    }

    // MARK: Pictures

    private func ground(_ layout: GraphLayout, _ palette: Palette, _ size: CGSize, hours: HourStage?) -> some View {
        let marks = SkyMarks(layout, hours: hours)
        return ZStack(alignment: .topLeading) {
            if let colors = layout.sky.picture(layout.stage, step: 2) {
                Image(decorative: colors, scale: 0.5).interpolation(.high)
            }
            if let picture = marks.picture.paint() {
                Image(decorative: picture, scale: marks.scale).offset(x: marks.frame.minX, y: marks.frame.minY)
            }
            canvas(layout, palette, size) { paint, context in
                paint.glow(in: context)
                paint.paper(in: context)
                paint.nights(in: context)
                paint.ground(in: context)
                paint.edge(in: context)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    private func canvas(
        _ layout: GraphLayout, _ palette: Palette, _ size: CGSize,
        _ draw: @escaping (SheetPaint, GraphicsContext) -> Void
    ) -> some View {
        Canvas { context, _ in draw(SheetPaint(layout: layout, palette: palette, size: layout.stage.size), context) }
            .frame(width: size.width, height: size.height)
    }

    private func save(_ view: some View, _ size: CGSize, _ name: String, scale: CGFloat = 2) throws {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = scale
        let image = try #require(renderer.cgImage)
        let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
        try data.write(to: out.appending(path: "\(name).png"))
    }

    // MARK: Where it stands

    private func hex(_ color: LinearColor) -> String {
        "#" + [color.red, color.green, color.blue].map { light in
            let shown = light <= 0.0031308 ? 12.92 * light : 1.055 * pow(light, 1 / 2.4) - 0.055
            return String(format: "%02x", Int((min(1, max(0, shown)) * 255).rounded()))
        }.joined()
    }

    private func look(_ layout: GraphLayout, _ palette: Palette) -> [String: Any] {
        let colors = layout.spots.map { TemperatureScale.color(celsius: $0.hour.temperature) }
        let symbols = GraphSymbols(layout: layout, palette: palette)
        return [
            "dots": colors.map(hex),
            "rings": colors.map { hex(palette.isDark ? $0 : $0.deepened(on: palette.lit)) },
            "lights": layout.spots.map { hex(layout.sky.rim(Double($0.slot)).color) },
            "symbols": layout.symbols.map { symbol in
                let own = symbols.colors(symbol)
                return [
                    "cloud": hex(own.cloud), "drop": hex(own.drop), "sun": hex(own.sun), "moon": hex(own.moon),
                    "shade": symbols.shade(behind: own.cloud, symbol),
                ] as [String: Any]
            },
            "paper": [hex(palette.lit), hex(palette.paper)], "ink": hex(palette.ink), "ink2": hex(palette.ink2),
            "blue": hex(palette.blue), "rain": hex(palette.rain), "cast": hex(palette.cast),
        ]
    }

    private func names(_ layout: GraphLayout) -> [[String: Any]] {
        (layout.days + [layout.title]).map { name in
            [
                "text": name.label.text, "x": name.label.frame.midX, "y": name.label.frame.midY,
                "ink": hex(name.ink), "shade": name.shade.map { [$0.isWhite ? 1 : 0, $0.share] } ?? [],
            ]
        }
    }

    private func stand(_ layout: GraphLayout) -> [String: Any] {
        let stage = layout.stage
        func middle(_ label: GraphLayout.Label) -> [String: Any] {
            ["text": label.text, "x": label.frame.midX, "y": label.frame.midY]
        }
        return [
            "first": stage.first, "hour": stage.hourWidth, "hours": stage.hours, "rain": stage.rain,
            "wind": stage.wind, "names": stage.names, "title": [stage.title.x, stage.title.y], "margin": stage.margin,
            "frog": [stage.frogWidth, stage.frogChin], "rainRoom": stage.rainRoom,
            "heights": (0...142).map { layout.line.y(at: stage.x(Double($0) / 2)) },
            "figures": layout.figures.map(middle), "labels": layout.hours.map(middle), "sums": layout.sums.map(middle),
            "bars": layout.bars.map { [$0.midX, $0.width, $0.height] }, "dry": layout.dryHours.map(\.x),
            "symbols": layout.symbols.map { ["slot": $0.slot, "name": $0.name, "x": $0.center.x, "y": $0.center.y] },
            "winds": layout.winds.map { mark in
                middle(mark.label).merging(["arrow": mark.arrow.x, "turn": mark.turn ?? -1]) { $1 }
            },
        ]
    }

    private func readout(_ stage: HourStage) -> [String: Any] {
        let place = stage.readout
        return [
            "shelf": stage.shelf!, "end": stage.label, "y": place.y, "number": place.number,
            "numberTop": place.numberTop, "words": place.words, "condition": place.condition, "rain": place.rain,
            "wind": place.wind, "frog": [stage.frog.minX, stage.frog.minY, stage.frog.width, stage.frog.height],
            "step": stage.road.step, "content": stage.road.content, "corner": Stage.corner, "top": stage.top,
        ]
    }
}
