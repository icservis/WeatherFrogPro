import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the chart gallery instead of this view when the app is started with `-showChartGallery YES`.
    ///
    /// Further arguments: `-chartCases normal,frost`, `-chartWidth 800`, `-chartHeight 260`,
    /// `-chartDark YES` and `-chartPin start`, `end` or a number of hours from the start.
    /// A release build has no gallery and keeps the view.
    @ViewBuilder func chartGalleryHook() -> some View {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "showChartGallery") {
            MeteogramGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if DEBUG

private struct MeteogramGallery: View {
    private let cases: [MeteogramCase]
    private let width: Double
    private let height: Double
    private let dark: Bool
    private let pin: String?

    init() {
        let defaults = UserDefaults.standard
        let names = defaults.string(forKey: "chartCases")?.split(separator: ",").map(String.init)
        cases = names.map { names in names.compactMap(MeteogramCase.init) } ?? MeteogramCase.allCases
        width = defaults.double(forKey: "chartWidth")
        height = defaults.object(forKey: "chartHeight") == nil ? 260 : defaults.double(forKey: "chartHeight")
        dark = defaults.bool(forKey: "chartDark")
        pin = defaults.string(forKey: "chartPin")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(cases, id: \.self) { item in
                    MeteogramCaseView(item: item, height: height, pin: pin)
                }
            }
            .frame(width: width > 0 ? width : nil)
            .padding(.vertical, 8)
            .padding(.horizontal, width > 0 ? 10 : 8)
        }
        .background(Color(.page))
        .preferredColorScheme(dark ? .dark : .light)
        #if os(macOS)
        // Takes the picture when started with `-snapshot YES`.
        .modifier(AttentionObserver { _, _ in })
        #endif
    }
}

private struct MeteogramCaseView: View {
    let item: MeteogramCase
    let height: Double
    let pin: String?

    @Environment(\.weatherFormat) private var format

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: item.rawValue)
                .font(.headline)
                .foregroundStyle(Color(.ink))
            MeteogramView(
                forecast: item.forecast, timeZone: MeteogramCase.timeZone, now: MeteogramCase.now,
                pinned: pinned)
                .frame(height: height)
                .environment(\.weatherFormat, item.format(from: format))
        }
    }

    private var pinned: Date? {
        switch pin {
        case "start": MeteogramCase.now
        case "end": MeteogramCase.now.addingTimeInterval(96 * 3600)
        default: pin.flatMap(Double.init).map { MeteogramCase.now.addingTimeInterval($0 * 3600) }
        }
    }
}

/// Made-up hours, the same at every start.
private enum MeteogramCase: String, CaseIterable {
    case normal, frost, flat, downpour, drizzle, snow, polarNight, missingHours, fiveHours, fahrenheit

    /// 24 December 2026, 16:20 UTC.
    static let now = Date(timeIntervalSince1970: 1_798_129_200)
    static let timeZone = TimeZone(identifier: "Europe/Prague") ?? .gmt

    func format(from settings: WeatherFormat) -> WeatherFormat {
        var format = settings
        if self == .fahrenheit { format.choices.temperature = .fahrenheit }
        return format
    }

    var forecast: Forecast {
        let hour: TimeInterval = 3600
        let first = Date(timeIntervalSince1970: (Self.now.timeIntervalSince1970 / hour).rounded(.down) * hour)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.timeZone
        let today = calendar.startOfDay(for: Self.now)
        let count = self == .fiveHours ? 5 : 96

        let hours: [HourForecast] = (0..<count).compactMap { index in
            if self == .missingHours, (10..<17).contains(index) || (30..<31).contains(index)
                || (32..<36).contains(index) { return nil }
            let date = first.addingTimeInterval(Double(index) * hour)
            let clock = calendar.component(.hour, from: date)
            let isDaylight = self != .polarNight && (8..<16).contains(clock)
            let amount = amount(index)
            let temperature = temperature(index, clock: clock)
            let kind: PrecipitationKind = amount == 0 ? .none
                : self != .snow ? .rain : (30..<40).contains(index) ? .mixed : .snow
            let condition: WeatherCondition = switch kind {
            case .snow: .snow
            case .mixed: .sleet
            case .rain: amount > 8 ? .heavyRain : amount < 0.5 ? .drizzle : .rain
            default: isDaylight ? .partlyCloudy : clock.isMultiple(of: 12) ? .clear : .cloudy
            }
            let symbol = switch condition {
            case .snow: "cloud.snow"
            case .sleet: "cloud.sleet"
            case .heavyRain: "cloud.heavyrain"
            case .drizzle: "cloud.drizzle"
            case .rain: "cloud.rain"
            case .partlyCloudy: "cloud.sun"
            case .clear: "moon.stars"
            default: "cloud"
            }
            return HourForecast(
                date: date, condition: condition, symbolName: symbol, isDaylight: isDaylight,
                temperature: temperature, feelsLike: temperature - 3, dewPoint: temperature - 3, precipitation: kind,
                precipitationChance: amount > 0 ? 0.7 : 0.1, precipitationAmount: amount,
                snowfall: kind == .snow ? amount * 10 : 0, humidity: 0.8, pressure: 1015, cloudCover: 0.6,
                visibility: 20_000, uvIndex: 0,
                wind: Wind(
                    speed: 2 + 2.5 * abs(sin(Double(index) / 11)), gust: amount > 0 ? 11 : nil,
                    direction: Double((250 + index * 4) % 360)))
        }

        let days: [DayForecast] = (0..<6).map { index in
            let start = calendar.date(byAdding: .day, value: index, to: today) ?? today
            func at(_ clock: Double) -> Date { start.addingTimeInterval(clock * hour) }
            return DayForecast(
                date: start, condition: .cloudy, symbolName: "cloud", high: 8, low: 3, precipitation: .rain,
                precipitationChance: 0.5, precipitationAmount: 2, snowfall: 0, uvIndex: 0,
                wind: Wind(speed: 4, gust: nil, direction: 250),
                sun: self == .polarNight
                    ? SunTimes(dawn: nil, sunrise: nil, noon: nil, sunset: nil, dusk: nil)
                    : SunTimes(dawn: at(7.4), sunrise: at(8), noon: at(12), sunset: at(16), dusk: at(16.6)))
        }

        let expires = Self.now.addingTimeInterval(hour)
        return Forecast(
            place: Coordinate(latitude: 50.08, longitude: 14.42)!, fetchedAt: Self.now, current: nil,
            hours: Expiring(hours, expires: expires), days: Expiring(days, expires: expires), warnings: nil)
    }

    private func temperature(_ index: Int, clock: Int) -> Double {
        let daily = sin(Double(clock - 9) / 24 * 2 * .pi)
        let drift = sin(Double(index) / 17)
        return switch self {
        case .frost: -0.5 + 4 * daily + 2 * drift
        case .flat: 5
        case .snow: -3 + 2 * daily + drift
        case .polarNight: -12 + 1.5 * drift
        default: 6.5 + 2.5 * daily + 1.5 * drift
        }
    }

    private func amount(_ index: Int) -> Double {
        let showers: [Int: Double] = [7: 0.4, 8: 1.2, 9: 2.4, 10: 1.6, 11: 0.3, 40: 0.2, 41: 1.8, 42: 0.9]
        return switch self {
        case .flat, .frost, .polarNight: 0
        case .downpour: [20: 0.1, 21: 2, 22: 9, 23: 28, 24: 60, 25: 34, 26: 6, 27: 0.5][index] ?? showers[index] ?? 0
        case .drizzle: (5..<20).contains(index) || (44..<60).contains(index) ? 0.1 : 0
        case .snow: (3..<12).contains(index) || (30..<40).contains(index) ? 1.4 : showers[index] ?? 0
        case .fiveHours: index == 2 ? 0.8 : 0
        default: showers[index] ?? ((63..<71).contains(index) ? 0.3 : 0)
        }
    }
}
#endif
