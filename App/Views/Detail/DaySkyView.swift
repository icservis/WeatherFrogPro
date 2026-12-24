import SwiftUI
import WeatherFrogKit

/// The top of a day's page: the sky of its weather, the date and the frog on its branch.
struct DaySkyView: View {
    let moment: Moment
    let day: ForecastDay
    let days: [ForecastDay]
    let isToday: Bool
    @Binding var selection: Date?
    @Binding var isListing: Bool

    var body: some View {
        let headline = isToday ? moment.headline : nil
        let colors = sky(headline).colors
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                DateSwitcher(
                    date: day.date, days: days, timeZone: moment.timeZone,
                    selection: $selection, isListing: $isListing)
                if let note = moment.localTimeNote {
                    Text(note)
                        .font(.footnote)
                }
                if let headline {
                    NowBlock(headline: headline, timeZone: moment.timeZone)
                }
            }
            .padding([.top, .horizontal], 8)
            .frame(maxWidth: .infinity)
            // Solid behind the words: white is hard to read on the light end of the sky.
            .background(Color(colors.top))
            SkyFrog()
                .padding(.top, 20)
                .padding(.bottom, 4)
                .frame(maxWidth: .infinity)
                .background(LinearGradient(
                    colors: [Color(colors.top), Color(colors.bottom)], startPoint: .top, endPoint: .bottom))
        }
        .foregroundStyle(.white)
        .clipped()
    }

    private func sky(_ headline: Headline?) -> Sky {
        if let headline {
            Sky(condition: headline.condition, temperature: headline.temperature, isDaylight: headline.isDaylight)
        } else {
            day.forecast.map(Sky.init(day:)) ?? .day
        }
    }
}

extension Sky {
    fileprivate var colors: (top: ColorResource, bottom: ColorResource) {
        switch self {
        case .day: (.skyDayTop, .skyDayBottom)
        case .wet: (.skyWetTop, .skyWetBottom)
        case .frost: (.skyFrostTop, .skyFrostBottom)
        case .night: (.skyNightTop, .skyNightBottom)
        }
    }
}

/// The frog looking over its log, which is wider than the page so that both ends run off it.
private struct SkyFrog: View {
    var body: some View {
        Image(.frogOpen)
            .resizable()
            .scaledToFit()
            .frame(maxHeight: 190)
            .padding(.horizontal, -22)
            .accessibilityLabel(Text("Frog on a branch, eyes open"))
    }
}

private struct DateSwitcher: View {
    let date: Date
    let days: [ForecastDay]
    let timeZone: TimeZone
    @Binding var selection: Date?
    @Binding var isListing: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let index = days.firstIndex { $0.date == date }
        HStack(spacing: 4) {
            StepButton(title: "Previous day", symbol: "chevron.left", isEnabled: index.map { $0 > 0 } ?? false) {
                step(from: index, by: -1)
            }
            Button {
                isListing = true
            } label: {
                Text(verbatim: date.formatted(.inZone(timeZone).weekday(.wide).day().month(.wide)))
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHint(Text("Shows the list of days"))
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(from: index, by: 1)
                case .decrement: step(from: index, by: -1)
                @unknown default: break
                }
            }
            StepButton(title: "Next day", symbol: "chevron.right", isEnabled: index.map { $0 < days.count - 1 } ?? false) {
                step(from: index, by: 1)
            }
        }
        .frame(maxWidth: 420)
    }

    private func step(from index: Int?, by distance: Int) {
        guard let index, days.indices.contains(index + distance) else { return }
        withAnimation(reduceMotion ? nil : .default) { selection = days[index + distance].date }
    }
}

private struct StepButton: View {
    let title: LocalizedStringKey
    let symbol: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(title, systemImage: symbol, action: action)
            .labelStyle(.iconOnly)
            .font(.body.weight(.semibold))
            .buttonStyle(.plain)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
            // Kept in place at the ends, so that the date does not move.
            .opacity(isEnabled ? 1 : 0)
            .disabled(!isEnabled)
            .accessibilityHidden(!isEnabled)
    }
}

/// Now, in words and one large number.
private struct NowBlock: View {
    let headline: Headline
    let timeZone: TimeZone

    @ScaledMetric(relativeTo: .largeTitle) private var size = 72
    @Environment(\.weatherFormat) private var format

    var body: some View {
        VStack(spacing: 2) {
            Text(format.temperature(headline.temperature))
                .font(.system(size: size, weight: .heavy, design: .rounded))
                .accessibilityLabel(format.spokenTemperature(headline.temperature))
            Text(headline.condition.name)
                .font(.title3.bold())
            NowDetails(headline: headline)
                .font(.subheadline)
            if case .hour(let date) = headline.source {
                Text("Forecast for \(date.formatted(.inZone(timeZone).hour().minute()))",
                     comment: "The numbers are a forecast for this time of day, not an observation.")
                    .font(.footnote)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }
}
