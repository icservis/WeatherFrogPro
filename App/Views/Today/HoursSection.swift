import SwiftUI
import WeatherFrogKit

/// The next hours and under them the parts of the day in view.
struct HoursSection: View {
    let hours: [HourForecast]
    let now: Date
    let run: HourRun
    let stage: Stage
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    let note: LocalizedStringResource?
    /// The day whose hours were asked for last.
    let jump: DayJump?

    /// How many hours the strip is swiped. Changes only from one hour to the next.
    @State private var column = 0
    @State private var position = ScrollPosition(edge: .leading)
    /// The day under each other, for the largest text sizes.
    @State private var listed: Date?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let look = run.look(at: column) { format.showsRain($0.precipitationAmount) }
        let day = look.day == run.days.first?.date ? nil : look.day
        VStack(spacing: 0) {
            if typeSize.isAccessibilitySize {
                HoursList(
                    run: run, day: listed, palette: palette, format: format, timeZone: timeZone, note: note
                ) { listed = nil }
                PartsRow(
                    hours: hours, now: now, day: nil, palette: palette, format: format, timeZone: timeZone)
                    .padding(.top, 24)
            } else {
                HoursStrip(
                    run: run, look: look, palette: palette, format: format, timeZone: timeZone, note: note,
                    column: $column, position: $position)
                PartsRow(
                    hours: hours, now: now, day: day, palette: palette, format: format, timeZone: timeZone)
                    .emerges(on: stage, over: 9)
                    .padding(.top, 15.5)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: day)
            }
        }
        .onChange(of: jump) {
            guard let jump else { return }
            listed = jump.day
            withAnimation(reduceMotion ? nil : .smooth) {
                position.scrollTo(x: run.offset(showing: jump.day, timeZone: timeZone) {
                    format.showsRain($0.precipitationAmount)
                })
            }
        }
    }
}

/// Asks for the hours of a day. Asking for the same day again is a new jump.
struct DayJump: Equatable {
    let day: Date
    private let id = UUID()
}
