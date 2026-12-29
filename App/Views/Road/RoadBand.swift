import SwiftUI
import WeatherFrogKit

/// The line of the drive: the temperature along the road before the skies of its stops. A finger on it goes from stop
/// to stop and never reads between two.
struct RoadBand: View {
    let drive: RoadDrive
    /// From edge to edge of the sheet, and as high as `RoadStage.band`.
    let size: CGSize
    let palette: Palette
    let read: (RoadStop.ID) -> Void

    /// How often a finger or VoiceOver has read another stop. It ticks for no other reason.
    @State private var ticks = 0
    @Environment(\.weatherFormat) private var format
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let line = RoadLine(
            stops: drive.stops.map { .init(share: $0.stop.share, celsius: $0.reading?.hour.temperature) },
            size: size, isMirrored: direction == .rightToLeft)
        let index = drive.stops.firstIndex { $0.id == drive.read }
        ZStack(alignment: .topLeading) {
            RoadBandSkies(
                skies: drive.stops.map { stop in
                    stop.reading.map {
                        RoadBandSkies.Sky(weather: $0.skyWeather(format), town: drive.name(of: stop.stop))
                    }
                },
                line: line, isDark: palette.isDark)
                .equatable()
            RoadBandLine(
                line: line, pieces: RoadLinePiece.all(of: RoadStretch.all(of: drive), gaps: line.gaps),
                palette: palette)
                .equatable()
            RoadBandMarks(drive: drive, line: line, read: index, palette: palette, format: format)
                .equatable()
            if let index {
                let share = line.stops[index].share
                RoadBandKnob(share: share, line: line, palette: palette)
                    .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: share)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: line.top - 44.4)
                Color.black
            }
        }
        .contentShape(.rect)
        .slides(RoadSlide { _, place in
            if let stop = line.stop(at: place) { go(to: stop) }
        } ended: {})
        // Counted from the left, and mirrored by the rule.
        .environment(\.layoutDirection, .leftToRight)
        // So much has to stand in a height that does not grow. What is read stands over it in any size.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: ticks)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The drive", comment: "Spoken for the line that goes from stop to stop of a drive."))
        .accessibilityValue(Text(verbatim: spoken(index)))
        .accessibilityAdjustableAction { way in
            guard let index else { return }
            switch way {
            case .increment: go(to: index + 1)
            case .decrement: go(to: index - 1)
            @unknown default: break
            }
        }
    }

    private func go(to stop: Int) {
        guard drive.stops.indices.contains(stop), drive.stops[stop].id != drive.read else { return }
        ticks += 1
        read(drive.stops[stop].id)
    }

    private func spoken(_ index: Int?) -> String {
        index.map { RoadWords(drive.stops[$0], of: drive, format: format).spokenStop } ?? ""
    }
}

/// The skies side by side. They are painted once and rest.
private struct RoadBandSkies: View, Equatable {
    struct Sky: Hashable {
        let weather: SkyWeather
        let town: String
    }

    /// Of every stop, `nil` without weather.
    let skies: [Sky?]
    let line: RoadLine
    let isDark: Bool

    private static let height: CGFloat = 196

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(RoadSkyPiece.all(of: line), id: \.stop) { piece in
                if let sky = skies[piece.stop] {
                    SmallSkyView(sky: SmallSky(
                        strip: sky.weather, isDark: isDark, size: CGSize(width: piece.width, height: Self.height),
                        aside: SmallSky.aside(of: sky.town), words: .zero, number: .zero, isMirrored: line.isMirrored))
                        .mask {
                            HStack(spacing: 0) {
                                LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: piece.leftFade)
                                Color.black
                                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: piece.rightFade)
                            }
                        }
                        .offset(x: piece.left)
                }
            }
        }
    }
}

/// The paper from the line down, and the line in the colours of the road.
private struct RoadBandLine: View, Equatable {
    let line: RoadLine
    let pieces: [RoadLinePiece]
    let palette: Palette

    var body: some View {
        Canvas { context, size in
            var paper = Path()
            let points = line.points(0...1).sorted { $0.x < $1.x }
            guard let left = points.first, let right = points.last else { return }
            paper.addLines(
                [CGPoint(x: 0, y: size.height), CGPoint(x: 0, y: left.y)] + points
                    + [CGPoint(x: size.width, y: right.y), CGPoint(x: size.width, y: size.height)])
            paper.closeSubpath()
            context.fill(paper, with: .color(Color(palette.paper)))
            for piece in pieces {
                var path = Path()
                path.addLines(line.points(piece.shares))
                context.stroke(
                    path, with: .color(palette.road(piece.hazard)),
                    style: StrokeStyle(
                        lineWidth: 6, lineCap: .round, lineJoin: .round, dash: piece.isDotted ? [0.01, 11] : []))
            }
        }
    }
}

/// Dots, symbols, degrees, times and names, only so many that none lies on another.
private struct RoadBandMarks: View, Equatable {
    let drive: RoadDrive
    let line: RoadLine
    let read: Int?
    let palette: Palette
    let format: WeatherFormat

    var body: some View {
        let places = line.stops.map { line.x($0.share) }
        let signs = RoadThinning.shown(places, read: read, apart: RoadThinning.signs)
        // Both ends always have theirs, and none comes or goes with the knob.
        let names = RoadThinning.shown(places, read: nil, apart: RoadThinning.names).sorted()
        ZStack(alignment: .topLeading) {
            ForEach(Array(drive.stops.enumerated()), id: \.element.id) { index, stop in
                if signs.contains(index) { sign(stop, at: line.point(stop.stop.share), isRead: index == read) }
            }
            RoadNameRow(places: names.map { places[$0] }) {
                ForEach(names, id: \.self) { index in
                    Text(verbatim: drive.trip.time(at: drive.stops[index].stop, format))
                        .roadFont(.footnote, .semibold)
                        .foregroundStyle(Color(palette.ink))
                }
                ForEach(names, id: \.self) { index in
                    Text(verbatim: drive.name(of: drive.stops[index].stop))
                        .roadFont(.caption2, .medium)
                        .foregroundStyle(Color(palette.ink2))
                        .minimumScaleFactor(0.8)
                }
            }
            .lineLimit(1)
            .position(x: line.width / 2, y: line.low + 68)
        }
    }

    @ViewBuilder private func sign(_ stop: RoadDrive.Stop, at spot: CGPoint, isRead: Bool) -> some View {
        let isKnown = stop.reading != nil
        Circle()
            .fill(isKnown ? .white : Color(palette.paper))
            .overlay { Circle().strokeBorder(palette.road(stop.reading?.hazard), lineWidth: isKnown ? 3.5 : 2) }
            .frame(width: 13, height: 13)
            .roadOutline(palette)
            .position(spot)
        if let reading = stop.reading {
            let hour = reading.hour
            WeatherSymbol(
                name: hour.symbolName, palette: palette.onSkies(isHot: reading.skyWeather(format).backdrop == .heat))
                .font(.system(size: 21))
                .background {
                    if palette.outline != nil { Circle().fill(.black.opacity(0.6)).frame(width: 36, height: 36) }
                }
                .shadow(color: .black.opacity(0.35), radius: 3)
                .position(x: spot.x, y: spot.y - 30)
            // The knob lies on the one that is read, and its number stands large over the line.
            if !isRead {
                Text(verbatim: format.temperature(hour.temperature))
                    .roadFont(.callout, .semibold)
                    .foregroundStyle(Color(palette.ink))
                    .fixedSize()
                    .position(x: spot.x + 2, y: spot.y + 21 + line.drop(at: spot))
            }
        }
    }
}

/// Goes along the line and not straight from stop to stop, so it is asked in every frame.
private struct RoadBandKnob: View, Animatable {
    var share: Double
    let line: RoadLine
    let palette: Palette

    nonisolated var animatableData: Double {
        get { share }
        set { share = newValue }
    }

    var body: some View {
        Circle()
            .fill(Color(palette.blue))
            .overlay { Circle().strokeBorder(.white, lineWidth: 4) }
            .roadOutline(palette)
            .frame(width: 24, height: 24)
            .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
            .position(line.point(share))
    }
}
