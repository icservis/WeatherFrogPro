import SwiftUI
import WeatherFrogKit

/// The drawing of the sun's way, with its times where the line crosses the ground.
struct SunWay: View {
    let arc: SunArc
    let now: Date
    let sun: SunTimes?
    /// `nil` when the times stand elsewhere.
    let labels: SunLabels?
    let palette: Palette

    /// Text size over the usual one, in hundredths, because a scaled 1 would be rounded.
    @ScaledMetric(relativeTo: .title2) private var hundredth = 100

    var body: some View {
        let text = labels == nil ? 1 : hundredth / 100
        GeometryReader { space in
            let width = space.size.width
            let rooms = rooms(in: width, text: text)
            ZStack(alignment: .topLeading) {
                SunDrawing(arc: arc, palette: palette)
                SunNow(arc: arc, share: arc.share(of: now), width: width, times: times(in: rooms), palette: palette)
                if arc.kind == .rises, let labels {
                    SunTagLayout {
                        if let time = labels.sunrise {
                            SunTag(name: Text("Sunrise"), time: time, alignment: .leading, palette: palette)
                                .layoutValue(key: SunTagRoom.self, value: SunTagRoom(range: rooms.sunrise))
                        }
                        if let time = labels.sunset {
                            SunTag(name: Text("Sunset"), time: time, alignment: .trailing, palette: palette)
                                .layoutValue(
                                    key: SunTagRoom.self, value: SunTagRoom(range: rooms.sunset, isAtItsEnd: true))
                        }
                    }
                    .frame(
                        height: rooms.isBeside ? arc.horizon - SunTagRooms.air : nil,
                        alignment: rooms.isBeside ? .bottom : .top)
                    .padding(.top, rooms.isBeside ? 0 : arc.horizon + 10)
                } else if let whole = labels?.wholeDay {
                    Text(whole)
                        .font(.title2.weight(.medium))
                        .tracking(-0.44)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, 20)
                        .padding(.top, 8)
                }
            }
        }
        .frame(height: max(arc.foot, arc.horizon + 20 + 42 * text))
    }

    private func rooms(in width: CGFloat, text: CGFloat) -> SunTagRooms {
        // About as wide as the longer one is written.
        let signs = max(labels?.sunrise?.count ?? 0, labels?.sunset?.count ?? 0)
        return SunTagRooms(
            arc: arc, width: width, sunrise: sun?.sunrise, sunset: sun?.sunset, now: now,
            time: CGSize(width: CGFloat(signs) * 11.2 * text, height: 26 * text))
    }

    /// From the left edge of the time of sunrise to the right edge of that of sunset, under the ground.
    private func times(in rooms: SunTagRooms) -> ClosedRange<CGFloat>? {
        guard arc.kind == .rises, !rooms.isBeside, labels?.sunrise != nil, labels?.sunset != nil else { return nil }
        return rooms.sunrise.lowerBound...rooms.sunset.upperBound
    }
}

/// The room of one time, which stands at one end of it.
private struct SunTagRoom: LayoutValueKey {
    static let defaultValue = SunTagRoom(range: 0...0)

    var range: ClosedRange<CGFloat>
    var isAtItsEnd = false
}

/// Gives each time no more than its room, with both on the same foot when only one name takes two lines.
private struct SunTagLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: subviews.map { size(of: $0).height }.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for tag in subviews {
            let room = tag[SunTagRoom.self]
            tag.place(
                at: CGPoint(
                    x: bounds.minX + (room.isAtItsEnd ? room.range.upperBound : room.range.lowerBound), y: bounds.maxY),
                anchor: room.isAtItsEnd ? .bottomTrailing : .bottomLeading, proposal: Self.offer(room))
        }
    }

    private func size(of tag: LayoutSubview) -> CGSize { tag.sizeThatFits(Self.offer(tag[SunTagRoom.self])) }

    private static func offer(_ room: SunTagRoom) -> ProposedViewSize {
        ProposedViewSize(width: room.range.upperBound - room.range.lowerBound, height: nil)
    }
}

private struct SunTag: View {
    let name: Text
    let time: String
    let alignment: HorizontalAlignment
    let palette: Palette

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            name
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color(palette.ink2))
                .lineLimit(2)
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
            Text(time)
                .font(.title2.weight(.medium))
                .tracking(-0.44)
                .monospacedDigit()
                .lineLimit(1)
        }
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
    }
}

/// The line, orange over the ground and grey under it.
private struct SunDrawing: View {
    let arc: SunArc
    let palette: Palette

    private static let low = LinearColor(hex: 0xff7a1c)
    private static let middle = LinearColor(hex: 0xffae12)
    private static let high = LinearColor(hex: 0xffc21c)
    private static let light = LinearColor(hex: 0xffb515)

    var body: some View {
        Canvas { context, size in
            let line = arc.line(width: size.width)
            let ink = Color(palette.ink)
            let ground = CGRect(x: 0, y: arc.horizon, width: size.width, height: size.height - arc.horizon)
            context.fill(Path(ground), with: .linearGradient(
                Gradient(colors: [ink.opacity(palette.isDark ? 0.13 : 0.09), ink.opacity(0)]),
                startPoint: ground.origin, endPoint: CGPoint(x: 0, y: size.height)))
            context.stroke(line, with: .color(ink.opacity(0.2)), lineWidth: 5)

            guard arc.kind != .staysDown else { return }
            context.clip(to: Path(CGRect(x: 0, y: -10, width: size.width, height: arc.horizon + 10)))
            let top = arc.peak
            let bottom = CGPoint(x: 0, y: arc.horizon)
            var area = line
            area.addLine(to: CGPoint(x: size.width, y: arc.horizon))
            area.addLine(to: bottom)
            area.closeSubpath()
            let light = Color(Self.light)
            context.fill(area, with: .linearGradient(
                Gradient(colors: [
                    light.opacity(palette.isDark ? 0.3 : 0.34), light.opacity(palette.isDark ? 0.02 : 0.04),
                ]),
                startPoint: CGPoint(x: 0, y: top), endPoint: bottom))
            // The grey line would show through the edges of the orange one.
            context.stroke(line, with: .color(Color(palette.paper)), lineWidth: 5)
            context.stroke(line, with: .linearGradient(
                Gradient(stops: [
                    .init(color: Color(Self.low), location: 0), .init(color: Color(Self.middle), location: 0.55),
                    .init(color: Color(Self.high), location: 1),
                ]),
                startPoint: bottom, endPoint: CGPoint(x: 0, y: top)), lineWidth: 5)
        }
        // The line is as wide as this below its lowest point.
        .padding(.bottom, -2.5)
        .drawnFromLeft()
        .accessibilityHidden(true)
    }
}

/// The sun on its way, or a moon under the ground, with the word for now.
private struct SunNow: View {
    let arc: SunArc
    let share: CGFloat
    let width: CGFloat
    /// What the times of sunrise and sunset take up under the ground.
    let times: ClosedRange<CGFloat>?
    let palette: Palette

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Around midnight a little beside its time, or the edge of the page would cut it.
        let x = min(max(share * width, 17), width - 17)
        let y = arc.height(at: x / width)
        let isUp = y < arc.horizon - 2
        ZStack {
            if isUp {
                Circle().fill(Color(palette.paper)).frame(width: 34, height: 34).position(x: x, y: y)
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 19))
                    .foregroundStyle(Color(palette.sun))
                    .position(x: x, y: y)
            } else {
                Circle()
                    .fill(Color(palette.moon))
                    .stroke(Color(palette.paper), lineWidth: 4)
                    .frame(width: 17, height: 17)
                    .position(x: x, y: y)
            }
            // Hidden from VoiceOver as all of the drawing, and an ornament: it does not grow with the text,
            // and beside the largest text it would only be too small to read.
            if !typeSize.isAccessibilitySize {
                Text("Now")
                    .font(.system(size: 13, weight: .semibold))
                    .position(label(x: x, y: y, isUp: isUp))
            }
        }
        .accessibilityHidden(true)
    }

    /// Over the sun, under it where the page ends, and under the moon. Clear of the edges and of the
    /// times beside the moon.
    private func label(x: CGFloat, y: CGFloat, isUp: Bool) -> CGPoint {
        let half: CGFloat = 16
        let room = (half + 4)...(width - half - 4)
        let inside = min(max(x, room.lowerBound), room.upperBound)
        guard !isUp else { return CGPoint(x: inside, y: y < 48 ? y + 28 : y - 30) }
        guard let times else { return CGPoint(x: inside, y: y + 21) }
        let clear = x < times.lowerBound + half
            ? min(x, times.lowerBound - half - 2) : max(x, times.upperBound + half + 2)
        // Beside a time close to the edge there is no room left, but over the ground there is.
        return room.contains(clear) ? CGPoint(x: clear, y: y + 21) : CGPoint(x: inside, y: arc.horizon - 21)
    }
}
