import SwiftUI
import WeatherFrogKit

/// The next 72 hours of a wide window on one line that scrolls sideways. Rain opens a row of its own only while it is
/// in sight, and the line gives way to it.
struct WideHoursStrip: View, Equatable {
    let hours: WideHours
    let palette: Palette
    let format: WeatherFormat
    let timeZone: TimeZone
    let type: WideType
    /// The day whose hours were asked for last.
    let jump: DayJump?

    @State private var sight: Sight?
    @State private var position = ScrollPosition(edge: .leading)
    /// How many hours the keys have moved the strip to.
    @State private var hour = 0
    @FocusState private var isFocused: Bool
    /// The strip took the keys because a day's hours were asked for, not because somebody moved to it.
    @State private var isQuietlyFocused = false
    @AccessibilityFocusState private var isSpoken: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var direction

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.hours == other.hours && one.palette == other.palette && one.format == other.format
            && one.timeZone == other.timeZone && one.type == other.type && one.jump == other.jump
    }

    /// What of the strip can be seen. Changes only when rain comes or goes, and at the first step.
    private struct Sight: Equatable {
        var isWet: Bool
        var isMoved = false
    }

    var body: some View {
        let isWet = sight?.isWet ?? hours.isWet(from: 0)
        let level = isWet ? hours.wet : hours.dry
        ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
                WideHourGround(hours: hours, level: level, palette: palette)
                if !hours.spells.isEmpty {
                    WideHourRain(hours: hours, palette: palette, format: format, type: type)
                        .opacity(isWet ? 1 : 0)
                }
                WideHourLine(hours: hours, level: level, palette: palette)
                WideHourTexts(hours: hours, level: level, palette: palette, format: format, type: type)
            }
            .frame(width: hours.width, height: hours.height, alignment: .topLeading)
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) {
                SpokenHours(run: hours.dry.run, format: format, timeZone: timeZone, note: nil)
            }
        }
        .scrollIndicators(.hidden)
        .scrollPosition($position)
        .plainScrollEdge()
        .onScrollGeometryChange(for: Sight.self) { [hours] space in
            let offset = space.contentOffset.x
            let hour = Int((offset / hours.dry.run.grid.column).rounded())
            let isWet = hours.isWet(from: hour)
            return Sight(isWet: isWet, isMoved: offset > 8)
        } action: { _, new in
            withAnimation(reduceMotion || sight == nil ? nil : .smooth(duration: 0.3)) { sight = new }
        }
        .onScrollPhaseChange { _, phase, context in
            guard phase == .idle else { return }
            hour = Int((context.geometry.contentOffset.x / hours.dry.run.grid.column).rounded())
        }
        .frame(height: hours.height)
        .mask { SideFades(hasLeading: sight?.isMoved == true) }
        .focusable(interactions: .edit)
        .focused($isFocused)
        .focusEffectDisabled()
        .overlay(alignment: .bottom) { FocusMark(isOn: isFocused && !isQuietlyFocused, palette: palette) }
        .onChange(of: isFocused) { if !isFocused { isQuietlyFocused = false } }
        .onKeyPress(keys: [.leftArrow, .rightArrow]) {
            isQuietlyFocused = false
            return go(to: hour + 3 * $0.key.step(direction))
        }
        .onKeyPress(keys: [.home, .end]) {
            isQuietlyFocused = false
            return go(to: $0.key == .home ? 0 : hours.dry.run.stops.count)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Hour by hour", comment: "Spoken heading over the list of hours."))
        .accessibilityFocused($isSpoken)
        .onChange(of: jump) {
            guard let jump else { return }
            let x = hours.dry.run.offset(showing: jump.day, timeZone: timeZone) { format.showsRain($0) }
            _ = go(to: Int((x / hours.dry.run.grid.column).rounded()))
            if !isFocused { (isQuietlyFocused, isFocused) = (true, true) }
            isSpoken = true
        }
    }

    private func go(to wish: Int) -> KeyPress.Result {
        let last = max(0, hours.dry.run.stops.count - hours.sight)
        hour = min(max(0, wish), last)
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.4)) {
            position.scrollTo(x: CGFloat(hour) * hours.dry.run.grid.column)
        }
        return .handled
    }
}

extension KeyEquivalent {
    /// One on or one back for an arrow, whichever way people read.
    func step(_ direction: LayoutDirection) -> Int {
        (self == .rightArrow) == (direction == .leftToRight) ? 1 : -1
    }
}

/// A line under what the keys move, drawn while they do.
private struct FocusMark: View {
    let isOn: Bool
    let palette: Palette

    var body: some View {
        Capsule()
            .fill(Color(palette.blue))
            .frame(width: 44, height: 3)
            .opacity(isOn ? 1 : 0)
            .offset(y: 6)
            .accessibilityHidden(true)
    }
}

/// The strip goes on beyond both edges of the page.
private struct SideFades: View {
    let hasLeading: Bool

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                Color.black.opacity(hasLeading ? 0 : 1)
            }
            .frame(width: 40)
            Color.black
            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: 40)
        }
        // What stands under the strip while the keys move it.
        .padding(.bottom, -12)
    }
}

/// The line, or all under it, as high as rain leaves it. Both states differ only in their height, so one path is
/// stretched to the other.
private struct HourShape: Shape {
    let path: Path
    let top: CGFloat
    /// Of the height without rain.
    var share: CGFloat

    var animatableData: CGFloat {
        get { share }
        set { share = newValue }
    }

    func path(in rect: CGRect) -> Path {
        path.applying(CGAffineTransform(a: 1, b: 0, c: 0, d: share, tx: 0, ty: top * (1 - share)))
    }
}

extension WideHours {
    fileprivate func share(_ level: Level) -> CGFloat {
        guard level == wet, let dryEnd = dry.run.stops.map(\.y).max(), let wetEnd = wet.run.stops.map(\.y).max(),
              dryEnd > dry.run.top + 0.01 else { return 1 }
        return (wetEnd - dry.run.top) / (dryEnd - dry.run.top)
    }
}

/// The light of the line on the paper under it, darker by night.
private struct WideHourGround: View {
    let hours: WideHours
    let level: WideHours.Level
    let palette: Palette

    var body: some View {
        let run = level.run
        // Far below the labels, so that its foot stays out of sight also where the line is pressed flat.
        let area = HourShape(
            path: Path(hours.dry.run.ground(to: 20 * run.labels)), top: run.top, share: hours.share(level))
        ZStack(alignment: .topLeading) {
            ForEach(hours.nights, id: \.lowerBound) { night in
                LinearGradient(
                    stops: [
                        .init(color: ink(palette.isDark ? 0.09 : 0.075), location: 0),
                        .init(color: ink(palette.isDark ? 0.08 : 0.065), location: 0.6),
                        .init(color: ink(0), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom)
                    .frame(width: night.upperBound - night.lowerBound, height: run.labels + 18 - run.top)
                    .offset(x: night.lowerBound, y: run.top)
            }
            Rectangle()
                .fill(run.colors)
                .frame(width: hours.width, height: run.labels - 4 - run.top)
                .mask {
                    LinearGradient(
                        colors: [.black.opacity(palette.isDark ? 0.36 : 0.34), .clear], startPoint: .top,
                        endPoint: .bottom)
                }
                .mask {
                    HStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                            .frame(width: run.grid.lead + 30)
                        Color.black
                    }
                }
                .offset(y: run.top)
        }
        .frame(width: hours.width, height: run.labels + 18, alignment: .topLeading)
        .clipShape(area)
    }

    private func ink(_ opacity: Double) -> Color { Color(palette.ink).opacity(opacity) }
}

private struct WideHourLine: View {
    let hours: WideHours
    let level: WideHours.Level
    let palette: Palette

    var body: some View {
        let run = level.run
        HourShape(path: Path(hours.dry.run.line), top: run.top, share: hours.share(level))
            .stroke(run.colors, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
        if run.startsNow, let now = run.stops.first {
            Circle()
                .fill(Color(TemperatureScale.color(celsius: now.hour.temperature)))
                .stroke(Color(palette.paper), lineWidth: 4)
                .frame(width: 17, height: 17)
                .position(x: now.x, y: now.y)
        }
    }
}

/// Rain or snow hangs from its hours, and a spell says its sum once.
private struct WideHourRain: View {
    let hours: WideHours
    let palette: Palette
    let format: WeatherFormat
    let type: WideType

    var body: some View {
        let run = hours.wet.run
        let color = Color(palette.rain)
        let width = min(20, run.grid.column - 12)
        Path { path in
            for stop in run.stops where format.showsRain(stop.hour) {
                let drop = run.drop(stop.hour.precipitationAmount)
                path.addPath(
                    UnevenRoundedRectangle(
                        bottomLeadingRadius: min(6, drop - 1), bottomTrailingRadius: min(6, drop - 1))
                        .path(in: CGRect(x: stop.x - width / 2, y: 0, width: width, height: drop)))
            }
        }
        .fill(LinearGradient(colors: [color.opacity(0.35), color], startPoint: .top, endPoint: .bottom))
        .frame(width: hours.width, height: run.rainRoom)
        .offset(y: run.rain)
        ForEach(hours.spells) { spell in
            HStack(spacing: 5 * type.scale) {
                Text(verbatim: spell.amount)
                    .font(type.smallStrong.font)
                    .foregroundStyle(Color(palette.blue))
                Text(verbatim: spell.chance)
                    .font(type.small.font)
                    .foregroundStyle(Color(palette.ink2))
            }
            .fixedSize()
            .frame(height: type.small.line)
            .offset(x: spell.x, y: spell.foot + 3)
        }
    }
}

private struct WideHourTexts: View {
    let hours: WideHours
    let level: WideHours.Level
    let palette: Palette
    let format: WeatherFormat
    let type: WideType

    var body: some View {
        let run = level.run
        ForEach(hours.symbols) { symbol in
            let stop = run.stops[symbol.index]
            WeatherSymbol(name: symbol.name, palette: palette)
                .sized(19.2)
                .position(x: stop.x, y: stop.y - 24)
        }
        ForEach(Array(run.stops.enumerated()), id: \.element.id) { index, stop in
            if level.figures.contains(index) {
                Text(verbatim: format.temperature(stop.hour.temperature))
                    .font(type.figure.font)
                    .tracking(type.figure.tracking)
                    .foregroundStyle(Color(palette.ink))
                    .fixedSize()
                    // The degree sign hangs to the right of the middle.
                    .position(x: stop.x + 2, y: stop.y + 10 + type.figure.line / 2)
            }
        }
        ForEach(hours.labels) { label in
            let isLoud = label.kind != .hour
            Text(verbatim: label.text)
                .font((isLoud ? type.smallStrong : type.small).font)
                .foregroundStyle(Color(isLoud ? palette.ink : palette.ink2))
                .fixedSize()
                .position(x: label.x, y: run.labels + type.small.line / 2)
            if label.kind == .sunrise || label.kind == .sunset {
                Image(systemName: label.kind == .sunrise ? "sunrise.fill" : "sunset.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color(palette.ink2), Color(palette.sun))
                    .font(.system(size: 14))
                    .position(x: label.x, y: run.labels - 14)
            }
        }
        ForEach(hours.words) { word in
            HStack(spacing: 5 * type.scale) {
                Text(verbatim: word.name)
                    .font((word.temperature == nil ? type.strongHourWord : type.hourWord).font)
                    .foregroundStyle(Color(word.temperature == nil ? palette.ink : palette.ink2))
                if let temperature = word.temperature {
                    Text(verbatim: temperature)
                        .font(type.strongHourWord.font)
                        .foregroundStyle(Color(palette.ink))
                }
            }
            .tracking(type.hourWord.tracking)
            .fixedSize()
            .frame(height: type.hourWord.line)
            .offset(x: word.x, y: level.words)
        }
    }
}
