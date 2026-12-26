import SwiftUI
import WeatherFrogKit

extension View {
    /// Shows the lower sections of the Today page on the paper of a mood instead of this view when the app
    /// is started with `-showTodaySections YES`.
    ///
    /// Needs `-sampleMood`. Further arguments: `-sampleNow`, `-openDay 2` for an open day, counted from 0,
    /// `-sectionsFrom river|sun|wind|values|warnings` to begin further down, `-sectionsWidth 320`,
    /// `-sampleCoverage unsupported` for another reason why there is no warning, `-sampleWarnings 2` for as many,
    /// `-sectionsGaps YES` for a forecast without its fourth and fifth day and without hours after the second.
    /// Only builds with sample weather have it.
    @ViewBuilder func todaySectionsHook() -> some View {
        #if SAMPLE_WEATHER
        if UserDefaults.standard.bool(forKey: "showTodaySections") {
            TodaySectionsGallery()
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if SAMPLE_WEATHER

private struct TodaySectionsGallery: View {
    private enum Part: String, CaseIterable { case warnings, river, sun, wind, values, note }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weatherFormat) private var format

    @State private var showsWarnings = false

    private let sample = SectionsSample()
    private let first = UserDefaults.standard.string(forKey: "sectionsFrom").flatMap(Part.init) ?? .warnings
    private let width = UserDefaults.standard.double(forKey: "sectionsWidth")

    var body: some View {
        if let sample, let headline = sample.forecast.headline(at: sample.now) {
            let backdrop = Backdrop(
                condition: headline.condition, temperature: headline.temperature, isDaylight: headline.isDaylight)
            let palette = Palette(
                backdrop, isDark: colorScheme == .dark, hasIncreasedContrast: contrast == .increased)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Part.allCases.drop { $0 != first }, id: \.self) { part in
                        section(part, sample, palette)
                    }
                }
                .frame(maxWidth: width > 0 ? width : nil)
                .frame(maxWidth: .infinity)
            }
            .background(Color(palette.paper))
            #if os(macOS)
            // Takes the picture when started with `-snapshot YES`.
            .modifier(AttentionObserver { _, _ in })
            #endif
        }
    }

    @ViewBuilder private func section(_ part: Part, _ sample: SectionsSample, _ palette: Palette) -> some View {
        let forecast = sample.forecast
        let now = sample.now
        let hasWarnings = forecast.warnings?.value.warnings.isEmpty == false
        switch part {
        case .warnings:
            if hasWarnings { warnings(sample, palette) }
        case .river:
            DaysRiver(
                forecast: forecast, timeZone: sample.timeZone, now: now, palette: palette, format: format,
                opened: sample.opened, showHours: { _ in })
                .padding(.top, 56)
        case .sun:
            SunSection(forecast: forecast, timeZone: sample.timeZone, now: now, palette: palette, format: format)
                .padding(.top, 56)
        case .wind:
            WindSection(forecast: forecast, now: now, palette: palette, format: format).padding(.top, 22)
        case .values:
            ValuesSection(forecast: forecast, now: now, palette: palette, format: format).padding(.top, 24)
        case .note:
            if !hasWarnings { warnings(sample, palette).padding(.top, 36).padding(.bottom, 40) }
        }
    }

    private func warnings(_ sample: SectionsSample, _ palette: Palette) -> some View {
        WarningsSection(
            forecast: sample.forecast, timeZone: sample.timeZone, now: sample.now, palette: palette, format: format,
            checkedAt: sample.forecast.fetchedAt, showsAll: $showsWarnings)
    }
}

/// The weather of the mood asked for, at the mood's own town.
struct SectionsSample {
    let forecast: Forecast
    let now: Date
    let timeZone: TimeZone
    let opened: Date?
    private let place: Place

    /// As a whole page gets it.
    var moment: Moment {
        Moment(
            forecast: forecast, timeZone: timeZone, now: now, place: place, warningsCheckedAt: forecast.fetchedAt,
            credit: .sample)
    }

    init?() {
        let arguments = UserDefaults.standard
        guard let mood = SamplePlaces.mood,
              let place = SamplePlaces.town(mood.townKey).flatMap(Place.init(town:)),
              let (spot, own) = SamplePlaces.spots(nil, opened: mood.townKey).first else { return nil }
        let now = arguments.string(forKey: "sampleNow").flatMap { try? Date($0, strategy: .iso8601) } ?? mood.moment
        let made = Forecast.sample(mood, at: spot, date: now, timeZone: own.timeZone)
        let coverage = arguments.string(forKey: "sampleCoverage").flatMap(WarningReport.Coverage.init)
        let hasGaps = arguments.bool(forKey: "sectionsGaps")
        let allDays = made.days?.value ?? []
        let known = hasGaps ? Array(allDays.prefix(3) + allDays.dropFirst(5)) : allDays
        let hours = made.hours.map { hours in
            Expiring(
                hours.value.filter { hour in !hasGaps || known.count < 3 || hour.date < known[2].date },
                expires: hours.expires)
        }
        forecast = Forecast(
            place: made.place, fetchedAt: made.fetchedAt, current: made.current, hours: hours,
            days: made.days.map { Expiring(known, expires: $0.expires) },
            warnings: (coverage.map { WarningReport(coverage: $0, warnings: []) } ?? Self.warnings(at: spot)).map {
                Expiring($0, expires: now + 3600)
            } ?? made.warnings)
        let days = forecast.days?.value ?? []
        let index = arguments.object(forKey: "openDay") == nil ? -1 : arguments.integer(forKey: "openDay")
        self.now = now
        self.place = place
        timeZone = own.timeZone
        opened = days.indices.contains(index) ? days[index].date : nil
    }

    /// The first ones of the storm, with any weather.
    private static func warnings(at spot: Coordinate) -> WarningReport? {
        let count = UserDefaults.standard.integer(forKey: "sampleWarnings")
        guard count > 0, let zone = TimeZone(identifier: "Asia/Tokyo") else { return nil }
        let storm = Forecast.sample(.severe, at: spot, date: SampleMood.severe.moment, timeZone: zone)
        return WarningReport(coverage: .available, warnings: Array((storm.warnings?.value.warnings ?? []).prefix(count)))
    }
}
#endif
