import SwiftUI
import WeatherFrogKit

/// The words over the number: the place, the weather and what comes. Pinned, only the name stays.
struct TodayHeader: View {
    let name: String
    /// `nil` when there is no weather for now.
    let words: TodayWords?
    /// Why there is nothing newer.
    let trouble: ForecastError?
    /// The end of the first line is taken by a wheel that turns.
    let isRefreshing: Bool
    let stage: Stage
    let palette: Palette
    /// The page still stands as the one before it.
    let isHeld: Bool
    /// How the words under the name come then.
    let told: Animation
    /// The measured height of all the words, and the size of the name alone.
    @Binding var height: CGFloat
    @Binding var title: CGSize
    /// The measured size of the words under the name.
    @Binding var saying: CGSize

    @Environment(\.weatherFade) private var fade
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let motion = Motion(stage: stage)
        VStack(alignment: .leading, spacing: 0) {
            // The largest texts keep a line for each.
            NotedName(spacing: 12, isSpread: true, isStacked: stage.hasLargeText) {
                PlaceName(name: name, stage: stage, size: $title)
                    // On its own: it stays where it is, and with Reduce Motion the words around it do not glide.
                    .recolors()
                if let note = words?.note { TodayNote(text: note, motion: motion) }
            }
            // Inside of that for the words, with which the note would go at once where they do not glide.
            .transaction(value: words) { fade.carry(&$0) }
            .padding(.trailing, isRefreshing ? 26 : 0)
            .animation(.easeOut(duration: 0.2), value: isRefreshing)
            .padding(.bottom, 1.7)
            if words != nil || trouble != nil {
                VStack(alignment: .leading, spacing: 5.5) {
                    if let words {
                        Text(verbatim: words.condition)
                            .font(.title2)
                            .tracking(-0.44)
                            .fadesOver(words.condition)
                            .reads(words.spokenCondition)
                        VStack(alignment: .leading, spacing: 1.7) {
                            // Rather a line for each sentence than a break within one.
                            ViewThatFits(in: .horizontal) {
                                Text(verbatim: words.outlook.joined(separator: " "))
                                    .lineLimit(1)
                                SentenceLines(sentences: words.outlook)
                            }
                            if let wind = words.wind { Text(verbatim: wind) }
                        }
                        .font(.body.weight(.medium))
                        .tracking(-0.25)
                        .fadesOver(words.sentences)
                        .reads(words.sentences.joined(separator: " "))
                    }
                    // Also where only the days still hold.
                    if let trouble {
                        BalancedLines { Text(trouble.sentence).font(.subheadline).tracking(-0.15) }
                            .frame(maxWidth: 350, alignment: .leading)
                            // 8 under the words, and a little closer to the number than they are.
                            .padding(.top, words == nil ? 6.3 : 4.5)
                            .padding(.bottom, -4)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { saying = $0 }
                .follows(isNested: true) { Pose(opacity: motion.words($0)) }
                .animation(told) { $0.opacity(isHeld ? 0 : 1) }
            }
        }
        .foregroundStyle(Color(palette.words))
        // The note goes, and where it had a line the words glide up into its place.
        .transaction(value: words) { fade.carry(&$0, isStill: reduceMotion) }
        .recolors()
        .frame(width: stage.size.width - 2 * Stage.margin, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .follows { motion.header($0) }
    }
}

/// A name too long to stay beside the pinned frog gives way to a shorter one while he moves there.
private struct PlaceName: View {
    let name: String
    let stage: Stage
    @Binding var size: CGSize

    var body: some View {
        let motion = Motion(stage: stage)
        let isLong = size.width > stage.nameRoom
        let text = Text(verbatim: name).font(.title2.weight(.semibold)).tracking(-0.44)
        text
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .accessibilityAddTraits(.isHeader)
            .follows(isNested: true) { Pose(opacity: isLong ? motion.fullName($0) : 1) }
            .overlay(alignment: .leading) {
                if isLong {
                    text
                        .lineLimit(1)
                        .frame(width: stage.nameRoom, alignment: .leading)
                        .fixedSize()
                        .accessibilityHidden(true)
                        .follows(isNested: true) { Pose(opacity: motion.shortName($0)) }
                }
            }
    }
}

private struct SentenceLines: View {
    let sentences: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 1.7) {
            ForEach(sentences, id: \.self) { Text(verbatim: $0) }
        }
    }
}

private struct TodayNote: View {
    let text: String
    let motion: Motion

    var body: some View {
        Text(verbatim: text)
            .font(.subheadline)
            .tracking(-0.15)
            .fixedSize()
            .fadesOver(text)
            .reads(text)
            .follows(isNested: true) { Pose(opacity: motion.words($0)) }
    }
}

extension Wind {
    /// Worth a line of its own, and strong enough to drive the snow across.
    fileprivate var isStrong: Bool { speed >= 8 || (gust ?? 0) >= 14 }

    /// How strong wind drives what falls across the page, with north above: from -1, to the left, to 1.
    var push: Double {
        isStrong && direction.isFinite ? sin((direction + 180) * .pi / 180) : 0
    }
}

/// All that is told on the sky, over the rim, and takes room there.
struct ToldOnSky: Equatable {
    let words: TodayWords?
    let number: String
    let range: DayRange?
}

/// What the header says about now.
struct TodayWords: Equatable {
    let condition: String
    let spokenCondition: String
    let outlook: [String]
    /// Only when it is strong.
    let wind: String?
    /// When the numbers are a forecast and not an observation.
    let note: String?

    /// All that comes.
    var sentences: [String] { outlook + [wind].compactMap(\.self) }

    init(forecast: Forecast, headline: Headline, now: Date, timeZone: TimeZone, format: WeatherFormat) {
        let name = String(localized: headline.condition.name)
        if abs(headline.feelsLike - headline.temperature) > 1 {
            func text(_ temperature: String) -> String {
                String(
                    localized: "\(name), feels like \(temperature)",
                    comment: "The weather in words, then a temperature, as in: Rain, feels like 6°")
            }
            condition = text(format.temperature(headline.feelsLike))
            spokenCondition = text(format.spokenTemperature(headline.feelsLike))
        } else {
            condition = name
            spokenCondition = name
        }
        outlook = Outlook(
            hours: forecast.hours?.value ?? [], days: forecast.days?.value ?? [], headline: headline, now: now,
            timeZone: timeZone)?.sentences(format).map(\.keepingShortWords) ?? []
        wind = Self.wind(headline.wind, format: format)?.keepingShortWords
        note = if case .hour(let date) = headline.source {
            String(
                localized: "Forecast for \(date.formatted(.inZone(timeZone).hour().minute()))",
                comment: "The numbers are a forecast for this time of day, not an observation.")
        } else {
            nil
        }
    }

    private static func wind(_ wind: Wind, format: WeatherFormat) -> String? {
        guard wind.isStrong else { return nil }
        let gust = wind.gust ?? 0
        let speed = format.windSpeed(wind.speed)
        guard gust > 0 else {
            return String(localized: "Wind \(speed).", comment: "A sentence. A speed with its unit.")
        }
        return String(
            localized: "Wind \(speed), gusts \(format.windParts(gust).value).",
            comment: "A sentence. A speed with its unit, then a number in the same unit.")
    }
}
