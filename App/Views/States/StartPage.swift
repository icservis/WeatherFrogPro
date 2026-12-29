import SwiftUI
#if os(iOS)
import UIKit
#endif

/// A phone-sized window without any place, or with "My location" chosen and no position yet.
struct StartPage: View {
    let services: AppServices
    let window: WindowState
    /// There are places, and "My location" is the chosen one.
    let isSearchingHere: Bool
    let look: PhoneLook

    var body: some View {
        let scene = StartScene(isLocating: services.location.isLocating, problem: services.location.problem)
        let sentence = String(localized: scene.sentence)
        ScenePage(
            kind: .start(hasFoot: isSearchingHere), words: SceneWords(sentence: sentence, hasButton: !isSearchingHere),
            sign: .question, sky: .weather(.sun), mood: look.mood, place: nil, window: window, sounds: services.sounds,
            isWaiting: false, foot: isSearchingHere ? 112 : 34
        ) {
            WaysToAPlace(
                way: scene.way, isTight: isSearchingHere, location: services.location, window: window,
                palette: look.palette)
        }
        .overlay(alignment: .topTrailing) {
            // With places the buttons at the foot lead to it.
            if !isSearchingHere {
                RoundButton(
                    title: Text("Settings"), symbol: "gearshape.fill", symbolSize: 17, palette: look.palette
                ) { window.isShowingSettings = true }
                    // Or VoiceOver gives it the frame of the whole page once the sheet has gone.
                    .accessibilityElement(children: .contain)
                    .padding(.trailing, 16)
            }
        }
        // The first sentence is read with the page. What comes of a tap is news.
        .onChange(of: sentence) { if !window.isShowingRoad { Spoken.announce(sentence) } }
    }
}

/// The field that leads to the search, and the two ways without typing.
struct WaysToAPlace: View {
    let way: StartScene.Way
    /// Over the buttons at the foot, where the rows are closer.
    let isTight: Bool
    var hasField = true
    let location: LocationModel
    let window: WindowState
    let palette: Palette

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            if hasField {
                Button { window.isFinding = true } label: { FieldLabel(palette: palette) }
                    .buttonStyle(.plain)
            }
            VStack(spacing: isTight ? -8 : 0) {
                first
                Button { window.isShowingMap = true } label: {
                    WayLabel(text: "Choose on a map", symbol: "map.fill", palette: palette)
                }
            }
            .buttonStyle(RowButtonStyle(palette: palette))
            .padding(.horizontal, 18)
            .padding(.top, isTight ? 2 : 12)
        }
    }

    @ViewBuilder private var first: some View {
        switch way {
        case .locate:
            Button { location.ask() } label: {
                WayLabel(text: "Use my location", symbol: "location.fill", palette: palette)
            }
        case .wait:
            Button {} label: { WayLabel(text: "Use my location", symbol: nil, palette: palette) }
                .disabled(true)
        case .openSettings:
            Button {
                if let url = URL.locationSettings { openURL(url) }
            } label: {
                WayLabel(text: "Open Settings", symbol: "arrow.up.right", palette: palette)
            }
        }
    }
}

/// All symbols are as wide, so that the words stand under each other. Where the longest word does not fit beside
/// its symbol, it goes under it: no word is ever broken.
private struct WayLabel: View {
    let text: LocalizedStringResource
    /// `nil` while something turns there.
    let symbol: String?
    let palette: Palette

    @ScaledMetric(relativeTo: .title3) private var width = 21
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        // All in the title: the style of the row sets the type of a label, but only side by side.
        Label {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    sign
                    Words(text: String(localized: text))
                }
                VStack(alignment: .leading, spacing: 2) {
                    sign
                    Text(text)
                }
            }
        } icon: {
        }
    }

    private var sign: some View {
        Group {
            if let symbol {
                Image(systemName: symbol).imageScale(.small)
            } else {
                Wheel(size: width * 0.9, color: Color(palette.ink2))
            }
        }
        .foregroundStyle(Color(isEnabled ? palette.blue : palette.ink2))
        .frame(width: width)
    }
}

/// A text that asks for no more than its longest word, and takes what it gets.
private struct Words: View {
    let text: String

    var body: some View {
        ZStack(alignment: .leading) {
            VStack(spacing: 0) {
                ForEach(Set(text.split(separator: " ")).sorted(), id: \.self) { Text(verbatim: String($0)).fixedSize() }
            }
            .frame(height: 0)
            .hidden()
            Text(verbatim: text).frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The system's wheel at any size.
private struct Wheel: View {
    let size: CGFloat
    let color: Color

    #if os(iOS)
    private static let own = (size: 20.0, control: ControlSize.regular)
    #else
    private static let own = (size: 16.0, control: ControlSize.small)
    #endif

    var body: some View {
        ProgressView()
            .controlSize(Self.own.control)
            // It would grow with the text by itself, and then once more.
            .dynamicTypeSize(.large)
            .tint(color)
            .scaleEffect(size / Self.own.size)
            .frame(width: size, height: size)
    }
}

/// Looks like the field of the search, which opens with the keyboard.
private struct FieldLabel: View {
    let palette: Palette

    @ScaledMetric(relativeTo: .title3) private var size = 19
    @ScaledMetric(relativeTo: .title3) private var symbolWidth = 21

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .imageScale(.small)
                .fontWeight(.medium)
                .frame(width: symbolWidth)
                .accessibilityHidden(true)
            Text("Find a town")
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.system(size: size))
        .foregroundStyle(Color(palette.ink2))
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .frame(minHeight: 54)
        .modifier(Well(corner: 27, palette: palette))
        .contentShape(.rect(cornerRadius: 27))
    }
}

extension URL {
    /// Where the system lets a person change what the app may know of the place.
    static var locationSettings: URL? {
        #if os(iOS)
        URL(string: UIApplication.openSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")
        #endif
    }
}
