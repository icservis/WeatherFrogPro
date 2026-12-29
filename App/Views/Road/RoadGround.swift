#if SAMPLE_WEATHER
import SwiftUI
import WeatherFrogKit

/// Stands in for Apple's map, which is in none of the pictures that the Mac app draws of itself: the road, its dots and
/// its signs on a plain ground, where they would stand on the map as it is opened.
struct RoadGround: View {
    static let isOn: Bool = {
        #if os(macOS)
        if WindowSnapshot.isOn { return true }
        #endif
        return RoadGallery.isOn
    }()

    let state: RoadPageState
    let rest: RoadStage.Rest
    let stage: RoadStage
    let palette: Palette

    @State private var sizes: [RoadStop.ID: CGSize] = [:]
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(LinearColor(hex: palette.isDark ? 0x2b4648 : 0xe4eed8))
            if state.content(at: rest) == .drive, let drive = state.drive {
                let fit = RoadCamera.fit(
                    road: drive.trip.road, here: nil, rest: rest, in: stage, isMirrored: direction == .rightToLeft)
                let trace = RoadTrace(drive.trip.road, level: RoadTrace.level(fit))
                RoadStrokes(pieces: RoadStretch.all(of: drive).map { piece in
                    RoadStrokes.Piece(hazard: piece.hazard, points: trace.points(in: piece.shares).map(fit.point))
                }, palette: palette)
                .environment(\.layoutDirection, .leftToRight)
                RoadSignLayer(
                    drive: drive,
                    marks: RoadMarks(RoadMarks.Question(
                        drive: drive, fit: fit, signs: sizes, stage: stage, rest: rest,
                        isMirrored: direction == .rightToLeft), trace: trace),
                    isSmall: stage.hasSmallSigns(rest), palette: palette)
                    .background {
                        RoadSignMeasures(
                            drive: drive, isSmall: stage.hasSmallSigns(rest), palette: palette, sizes: $sizes)
                    }
            } else if !state.ends.isEmpty {
                let ends = state.ends.map(\.coordinate)
                let fit = RoadCamera.fit(
                    road: nil, ends: ends, here: nil, rest: rest == .typing ? .start : rest, in: stage,
                    isMirrored: direction == .rightToLeft)
                Group {
                    RoadDot(hazard: nil, isSmall: stage.hasSmallSigns(rest), palette: palette)
                        .position(fit.point(latitude: ends[1].latitude, longitude: ends[1].longitude))
                    RoadReadDot(palette: palette)
                        .position(fit.point(latitude: ends[0].latitude, longitude: ends[0].longitude))
                }
                .environment(\.layoutDirection, .leftToRight)
            } else if state.here != nil {
                RoadReadDot(palette: palette).position(stage.middle(rest == .typing ? .start : rest))
            }
            mark
        }
        .frame(width: stage.size.width, height: stage.size.height)
        .accessibilityHidden(true)
    }

    private var mark: some View {
        let frame = stage.mark(edge: stage.edge(rest))
        return HStack(spacing: 8) {
            Text(verbatim: "MAPS MARK")
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .overlay {
                    RoundedRectangle(cornerRadius: 3).strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
            Text(verbatim: "Legal").font(.system(size: 10)).underline()
        }
        .fixedSize()
        .foregroundStyle(Color(palette.ink))
        .offset(x: frame.minX, y: frame.minY)
    }
}

/// The road in the colours of its weather.
private struct RoadStrokes: View {
    struct Piece: Equatable {
        let hazard: RoadHazard?
        let points: [CGPoint]
    }

    let pieces: [Piece]
    let palette: Palette

    var body: some View {
        Canvas { context, _ in
            func stroke(_ points: [CGPoint], _ color: Color, _ width: CGFloat) {
                var path = Path()
                path.addLines(points)
                context.stroke(
                    path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            let whole = pieces.flatMap(\.points)
            if let outline = palette.outline { stroke(whole, Color(outline), RoadRoute.outline) }
            stroke(whole, palette.roadCasing, RoadRoute.casing)
            for piece in pieces { stroke(piece.points, palette.road(piece.hazard), RoadRoute.line) }
        }
    }
}
#endif
