#if SAMPLE_WEATHER
import SwiftUI
import WeatherFrogKit

/// In the arrangement of the drawing, 1342 x 996, so that both pictures can be put under each other.
struct RoadGallery: View {
    static let isOn = UserDefaults.standard.bool(forKey: "showRoadGallery")

    private let isDark = UserDefaults.standard.bool(forKey: "roadDark")
    private let trip = RoadSamples.Length(rawValue: UserDefaults.standard.string(forKey: "roadTrip") ?? "") ?? .normal
    private let isMirrored = UserDefaults.standard.bool(forKey: "roadMirrored")
    private let isUp = UserDefaults.standard.bool(forKey: "roadUp")
    private let states = (UserDefaults.standard.string(forKey: "roadStates") ?? "coming,partly,warned")
        .split(separator: ",").map(String.init)
    /// The name of a case: `xxxLarge`, `accessibility5`.
    private let typeSize = DynamicTypeSize.allCases.first {
        "\($0)" == UserDefaults.standard.string(forKey: "roadTypeSize")
    } ?? .large
    private let leaving = (UserDefaults.standard.string(forKey: "roadLeave")
        .flatMap { try? Date($0, strategy: .iso8601) }) ?? RoadSamples.leaving
    private let keyboard = UserDefaults.standard.double(forKey: "sampleKeyboard")
    private let towns = try? TownList()
    private let page = UserDefaults.standard.string(forKey: "roadPage") ?? "flow"
    private let sides = UserDefaults.standard.double(forKey: "roadSides")
    private let stage: RoadStage = {
        let arguments = UserDefaults.standard
        func number(_ key: String, _ usual: CGFloat) -> CGFloat {
            arguments.object(forKey: key) == nil ? usual : arguments.double(forKey: key)
        }
        let asked = arguments.string(forKey: "roadSize")?.split(separator: "x").compactMap { Double($0) } ?? []
        return RoadStage(
            size: asked.count == 2 ? CGSize(width: asked[0], height: asked[1]) : CGSize(width: 402, height: 874),
            safeTop: number("roadTop", 62), safeBottom: number("roadFoot", 34))
    }()

    var body: some View {
        Group {
            if ["flow", "slide", "pair", "open", "states"].contains(page) { phones } else { window }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, isDark ? .dark : .light)
        .dynamicTypeSize(typeSize)
        #if os(macOS)
        // Takes the picture when started with `-snapshot YES`.
        .modifier(AttentionObserver { _, _ in })
        #endif
    }

    /// One page that fills the picture, without a frame of any device.
    private var window: some View {
        page(page == "low" || page == "up" ? drive(page == "up" ? .up : .low) : state(page))
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            #if os(macOS)
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            #endif
    }

    private var phones: some View {
        HStack(alignment: .top, spacing: 34) {
            switch page {
            case "slide":
                phone("At Tábor", drive(.up, read: 1))
                // The drawing has a point between two stops here. Nothing is read there any more.
                phone("Finger slides on", drive(.up, read: 3))
                phone("At the end", drive(.up, read: RoadSamples.drive(trip)?.stops.last?.id))
            case "pair":
                phone("The map", drive(.low))
                phone("Pulled up", drive(.up))
            case "open":
                // On its way up, where one can see that the line is cut and what lies under it stands still.
                ForEach([0.1, 0.4, 0.75], id: \.self) { sheet(open: $0) }
            case "states":
                ForEach(states, id: \.self) { phone($0, state($0)) }
            default:
                phone("1. Where to", start(.start))
                phone("2. The map", drive(.low))
                phone("3. Pulled up", drive(.up))
            }
        }
        .padding(.top, 40)
        .padding(.horizontal, 34)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.96))
    }

    // MARK: What the pages show

    private func start(_ rest: RoadStage.Rest) -> RoadPageState {
        RoadPageState(here: RoadSamples.here, places: RoadSamples.places, now: RoadSamples.now, rest: rest)
    }

    private func drive(
        _ rest: RoadStage.Rest, _ weather: RoadSamples.Weather = .known, read: RoadStop.ID? = nil
    ) -> RoadPageState {
        var state = start(rest)
        state.drive = RoadSamples.drive(trip, weather, read: read, leaving: leaving)
        state.to = state.drive.map { .place($0.to) }
        return state
    }

    private var empty: RoadPageState {
        var state = start(.start)
        state.places = []
        return state
    }

    /// The page opens the field of the end that is missing.
    private var typingFrom: RoadPageState {
        var state = start(.typing)
        (state.from, state.to) = (nil, RoadSamples.places.first.map(RoadEnd.place))
        return state
    }

    private func search(_ search: RoadSearch) -> RoadPageState {
        var state = drive(.low)
        (state.search, state.drive) = (search, nil)
        return state
    }

    private func state(_ name: String) -> RoadPageState {
        if let weather = RoadSamples.Weather(rawValue: name) { return drive(isUp ? .up : .low, weather) }
        return switch name {
        case "start": start(.start)
        case "empty": empty
        case "typing": start(.typing)
        case "typingFrom": typingFrom
        case "locating": search(.locating)
        case "noLocation": search(.noLocation(.denied))
        case "noRoad": search(.failed(.noRoad))
        case "offline": search(.failed(.offline))
        case "tooMany": search(.failed(.tooMany))
        case "unavailable": search(.failed(.unavailable(detail: "sample")))
        default: search(.finding)
        }
    }

    // MARK: A phone

    private func phone(_ title: String, _ state: RoadPageState) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: title)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color(white: 0.2))
                .padding(.leading, 60)
            page(state)
                .overlay(alignment: .top) { if stage.safeTop > 40 { status } }
                .clipShape(.rect(cornerRadius: 48))
        }
    }

    private func page(_ state: RoadPageState) -> some View {
        RoadPage(state: state, actions: RoadActions())
            .safeAreaPadding(EdgeInsets(
                top: stage.safeTop, leading: sides, bottom: stage.safeBottom, trailing: sides))
            .frame(width: stage.size.width, height: stage.size.height)
            .environment(\.weatherCredit, .sample)
            .environment(\.towns, towns)
            .environment(\.layoutDirection, isMirrored ? .rightToLeft : .leftToRight)
            .environment(\.keyboardOnSheet, state.rest == .typing ? keyboard : 0)
            .overlay(alignment: .bottom) {
                // Where the keyboard would be.
                if state.rest == .typing { Color.gray.opacity(0.6).frame(height: keyboard) }
            }
    }

    @ViewBuilder private func sheet(open: CGFloat) -> some View {
        // As under a finger that came from below.
        let opening = RoadOpening(open: open, rest: 0)
        let palette = Palette.road(
            isDark: isDark, hasIncreasedContrast: UserDefaults.standard.bool(forKey: "roadContrast"))
        if let drive = RoadSamples.drive(trip, leaving: leaving) {
            RoadPaper(stage: stage, palette: palette, edge: stage.edge(open: open), window: WindowState()) {
                RoadSheet(
                    drive: drive, now: RoadSamples.now, stage: stage, opening: opening, credit: .sample,
                    palette: palette, actions: RoadActions(), pull: RoadPull(), measured: { _ in })
            }
            .frame(width: stage.size.width, height: stage.size.height, alignment: .top)
            .background(palette.headGround())
            .clipShape(.rect(cornerRadius: 48))
            .padding(.top, 41)
        }
    }

    private var status: some View {
        HStack {
            Text(verbatim: "08:00").font(.system(size: 17, weight: .semibold))
            Spacer()
            HStack(spacing: 6) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100percent")
            }
            .font(.system(size: 15, weight: .medium))
        }
        .foregroundStyle(isDark ? .white : .black)
        .padding(EdgeInsets(top: 19, leading: 52, bottom: 0, trailing: 30))
        .accessibilityHidden(true)
    }
}
#endif
