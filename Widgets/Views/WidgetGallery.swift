#if SAMPLE_WEATHER
import SwiftUI
import WeatherFrogKit
import WidgetKit

/// Every family at its real size. See `widgetGalleryHook`.
struct WidgetGallery: View {
    private let states: [WidgetSample]
    private let mode: GalleryMode
    private let sizes: GallerySizes
    private let typeSize: DynamicTypeSize?
    private let scheme: ColorScheme?

    @Environment(\.weatherFormat) private var format
    @Environment(\.dynamicTypeSize) private var systemTypeSize
    @Environment(\.colorScheme) private var systemScheme

    init() {
        let defaults = UserDefaults.standard
        states = defaults.string(forKey: "widgetState").flatMap(WidgetSample.init).map { [$0] } ?? WidgetSample.all
        mode = defaults.string(forKey: "widgetMode").flatMap(GalleryMode.init) ?? .full
        sizes = defaults.string(forKey: "widgetSizes").flatMap(GallerySizes.init) ?? .iPhone
        let name = defaults.string(forKey: "widgetTypeSize")
        scheme = switch defaults.string(forKey: "widgetScheme") {
        case "light": .light
        case "dark": .dark
        default: nil
        }
        typeSize = DynamicTypeSize.allCases.first { "\($0)" == name }
    }

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(states, id: \.name) { state in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: state.name).font(.caption).foregroundStyle(.white)
                        row(state.content(format))
                    }
                }
            }
            .padding(12)
        }
        .background(GalleryWall())
        #if os(macOS)
        // Takes the picture when started with `-snapshot YES`.
        .modifier(AttentionObserver { _, _ in })
        #endif
    }

    private func row(_ content: WidgetContent) -> some View {
        HStack(alignment: .top, spacing: 24) {
            GalleryWidget(content: content, family: .small, size: sizes.small, corner: sizes.corner, mode: mode)
            GalleryWidget(content: content, family: .medium, size: sizes.medium, corner: sizes.corner, mode: mode)
            GalleryWidget(content: content, family: .large, size: sizes.large, corner: sizes.corner, mode: mode)
            VStack(alignment: .leading, spacing: 24) {
                GalleryWidget(
                    content: content, family: .rectangular, size: sizes.rectangular, corner: 0, mode: .lockScreen)
                // As the phone shows it. The plate is the one of the system's widget list.
                GalleryWidget(
                    content: content, family: .rectangular, size: sizes.lockScreen, corner: 0, mode: .lockScreen)
                    .padding(GallerySizes.lockScreenMargin)
                    .background(.white.opacity(0.12), in: .rect(cornerRadius: 12))
            }
        }
        .dynamicTypeSize(typeSize ?? systemTypeSize)
        .environment(\.colorScheme, scheme ?? systemScheme)
    }
}

private enum GalleryMode: String {
    case full, tinted, clear, standBy, lockScreen
}

private enum GallerySizes: String {
    case iPhone, mac, smallest
    /// Lower than on any phone of its own size, as on a small phone with a zoomed screen.
    case iPadMini

    var small: CGSize { size(pick((170, 170), (164, 164), (155, 155), (141, 141))) }
    var medium: CGSize { size(pick((364, 170), (344, 164), (329, 155), (305.5, 141))) }
    var large: CGSize { size(pick((364, 382), (344, 344), (329, 345), (305.5, 305.5))) }
    var rectangular: CGSize { size(pick((172, 76), (172, 76), (153, 68), (153, 68))) }
    /// Kept by the system at every side of the rectangle, measured on an iPhone 18 Pro: of its 162 x 72 points the
    /// widget gets 148 x 58, on the Lock Screen and in the widget list.
    static let lockScreenMargin: CGFloat = 7
    var lockScreen: CGSize {
        let whole = size(pick((162, 72), (162, 72), (153, 68), (153, 68)))
        return CGSize(width: whole.width - 2 * Self.lockScreenMargin, height: whole.height - 2 * Self.lockScreenMargin)
    }
    var corner: CGFloat { pick(26, 20, 22, 20) }

    private func size(_ sides: (CGFloat, CGFloat)) -> CGSize { CGSize(width: sides.0, height: sides.1) }

    private func pick<Value>(_ iPhone: Value, _ mac: Value, _ smallest: Value, _ iPadMini: Value) -> Value {
        switch self {
        case .iPhone: iPhone
        case .mac: mac
        case .smallest: smallest
        case .iPadMini: iPadMini
        }
    }
}

/// One widget with what the system would put behind it.
private struct GalleryWidget: View {
    let content: WidgetContent
    let family: WidgetLine.Family
    let size: CGSize
    let corner: CGFloat
    let mode: GalleryMode

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            switch mode {
            case .full: WidgetGround(content: content, family: family)
            case .standBy: Color.black
            // Stand-ins, not the system's own glass and tint.
            case .tinted:
                LinearGradient(
                    colors: [Color(LinearColor(hex: 0x24323f)), Color(LinearColor(hex: 0x121a22))], startPoint: .top,
                    endPoint: .bottom)
            case .clear: Color(LinearColor(hex: 0x283446)).opacity(0.34)
            case .lockScreen: Color.clear
            }
            WidgetView(content: content, family: family)
        }
        .environment(\.widgetRenderingMode, renderingMode)
        .environment(\.widgetHasGround, mode != .standBy)
        .environment(\.widgetAccent, mode == .tinted ? Color(LinearColor(hex: 0x8fd0ff)) : .white)
        .environment(\.colorScheme, mode == .full ? colorScheme : .dark)
        .frame(width: size.width, height: size.height)
        .compositingGroup()
        .clipShape(.rect(cornerRadius: corner, style: .circular))
    }

    private var renderingMode: WidgetRenderingMode {
        switch mode {
        case .full, .standBy: .fullColor
        case .tinted, .clear: .accented
        case .lockScreen: .vibrant
        }
    }
}

/// Behind the widgets, dark enough for the Lock Screen's white.
private struct GalleryWall: View {
    var body: some View {
        LinearGradient(
            colors: [Color(LinearColor(hex: 0x33475c)), Color(LinearColor(hex: 0x1d2a3a))], startPoint: .top,
            endPoint: .bottom)
    }
}

private struct WidgetSample {
    let name: String
    private var mood = SampleMood.sun

    static let all = (SampleMood.allCases.map(\.rawValue) + ["warning", "carried", "expired", "noPlace", "removed"])
        .compactMap(WidgetSample.init)

    init?(_ name: String) {
        self.name = name
        if let mood = SampleMood(rawValue: name) {
            self.mood = mood
            return
        }
        switch name {
        case "expired", "noPlace", "removed": mood = .sun
        case "warning": mood = .frost
        case "carried", "carriedLongName": mood = .clearNight
        case "longWarning", "longName": mood = .rain
        default: return nil
        }
    }

    func content(_ format: WeatherFormat) -> WidgetContent {
        if name == "removed" { return .removedPlace }
        guard name != "noPlace", let place = SamplePlaces.book(nil, first: mood.townKey).pinned.first else {
            return .noPlace
        }
        var forecast = Forecast.sample(mood, at: place.coordinate, date: mood.moment, timeZone: place.timeZone)
        forecast = SkyHand.asked?.applied(to: forecast) ?? forecast
        if name == "frost" {
            // Its warning has a state of its own.
            forecast = Forecast(
                place: forecast.place, fetchedAt: forecast.fetchedAt, current: forecast.current, hours: forecast.hours,
                days: forecast.days, warnings: nil)
        }
        var content = name.hasPrefix("carried") ? Self.carried(at: place, format) : WidgetContent(
            place: place, forecast: name == "expired" ? nil : forecast, at: mood.moment,
            timeZone: place.timeZone, source: .sample, format: format)
        if name == "longName" || name == "carriedLongName" { content.place = "Llanfairpwllgwyngyll" }
        if name == "longWarning" {
            // As long as the longest titles of real warnings, 100 letters.
            content.warning = WidgetContent.Warning(
                title: "Ukázková výstraha: velmi silné bouřky s přívalovým deštěm, "
                    + "krupobitím a nárazy větru přes 90 km/h zde",
                severity: String(localized: OfficialWarning.Severity.extreme.name),
                agency: "Ukázková meteorologická služba")
        }
        return content
    }

    /// Made at 23:24, looked at the next morning at 8:00, with nothing newer in between.
    private static func carried(at place: Place, _ format: WeatherFormat) -> WidgetContent {
        let made = SampleMood.clearNight.moment.addingTimeInterval(43 * 60)
        let seen = made.addingTimeInterval(8.6 * 60 * 60)
        let forecast = Forecast.sample(.clearNight, at: place.coordinate, date: made, timeZone: place.timeZone)
        let timeline = WidgetTimeline(place: place, forecast: forecast, now: made, failures: 0)
        let entry = timeline.entries.last { $0.date <= seen }
        var shown = entry?.forecast
        if let hand = SkyHand.asked, let night = shown {
            // It changes the first hours, which have to be those that are looked at.
            shown = hand.applied(to: Forecast(
                place: night.place, fetchedAt: night.fetchedAt, current: night.current,
                hours: night.hours.map { hours in
                    Expiring(hours.value.filter { $0.date.addingTimeInterval(60 * 60) > seen }, expires: hours.expires)
                },
                days: night.days, warnings: night.warnings))
        }
        return WidgetContent(
            place: place, forecast: shown, at: seen, madeAt: entry?.madeAt, timeZone: timeline.timeZone,
            source: .sample, format: format)
    }
}
#endif
