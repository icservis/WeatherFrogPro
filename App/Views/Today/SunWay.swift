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
        // On a day of a few hours the ground is so high that times over it would reach into the title.
        let drop = labels?.sunrise == nil || arc.kind != .rises
            ? 0 : max(0, SunTagRooms.air + 46 * text - arc.horizon)
        GeometryReader { space in
            let width = space.size.width
            let rooms = rooms(in: width, text: text)
            let stand = SunStand(arc: arc, width: width, share: arc.share(of: now), times: times(in: rooms))
            ZStack(alignment: .topLeading) {
                SunDrawing(arc: arc, stand: stand, palette: palette)
                SunNow(arc: arc, stand: stand, width: width, palette: palette)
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
                    .padding(.top, rooms.isBeside ? 0 : arc.horizon + SunStand.names)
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
        .padding(.top, drop)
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

/// The sun on its way, or the moon under the ground, with the word for now, and half a sun where it rises and sets.
private struct SunNow: View {
    let arc: SunArc
    let stand: SunStand
    let width: CGFloat
    let palette: Palette

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if arc.kind == .rises, let up = arc.span(over: arc.horizon) {
                half(at: up.lowerBound * width, isSunrise: true)
                half(at: up.upperBound * width, isSunrise: false)
            }
            if stand.isUp {
                SunSign(isDark: palette.isDark)
                    .position(stand.center)
                    // It rises from behind the ground and sinks there.
                    .frame(height: arc.horizon)
                    .clipShape(OverGround())
            }
            SunHorizon(arc: arc, isDark: palette.isDark)
            if !stand.isUp {
                MoonSign(isDark: palette.isDark).position(stand.center)
            }
            // Hidden from VoiceOver as all of the drawing, and an ornament: it does not grow with the text,
            // and beside the largest text it would only be too small to read.
            if !typeSize.isAccessibilitySize {
                Text("Now")
                    .font(.system(size: 13, weight: .semibold))
                    .position(stand.word)
            }
        }
        .accessibilityHidden(true)
    }

    /// Makes way for the sun and the moon.
    @ViewBuilder private func half(at x: CGFloat, isSunrise: Bool) -> some View {
        if stand.leavesRoom(at: x, on: arc.horizon, width: HalfSunSign.size.width) {
            HalfSunSign(isSunrise: isSunrise)
                .position(x: x, y: arc.horizon - HalfSunSign.size.height / 2)
        }
    }
}

/// All but what is under the ground.
private struct OverGround: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 60, y: rect.minY - 60, width: rect.width + 120, height: rect.height + 60))
    }
}
