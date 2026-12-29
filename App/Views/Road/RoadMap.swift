import MapKit
import SwiftUI
import WeatherFrogKit

/// The Apple map with the road. It fills the window behind everything.
struct RoadMap: View {
    let state: RoadPageState
    let rest: RoadStage.Rest
    let stage: RoadStage
    let palette: Palette
    let actions: RoadActions

    /// A stop that was tapped. What leads on from there is kept out of the map, which would else be made anew with
    /// every point that the sheet is pulled.
    @State private var asked: RoadStop.ID?

    var body: some View {
        RoadLiveMap(
            drive: state.content(at: rest) == .drive ? state.drive : nil, ends: state.ends,
            here: state.here?.coordinate, rest: rest, stage: stage, palette: palette, asked: $asked)
            .equatable()
            .onChange(of: asked) {
                guard let asked else { return }
                actions.read(asked)
                self.asked = nil
            }
    }
}

private struct RoadLiveMap: View, Equatable {
    let drive: RoadDrive?
    let ends: [RoadPageState.Spot]
    let here: Coordinate?
    let rest: RoadStage.Rest
    let stage: RoadStage
    let palette: Palette
    @Binding var asked: RoadStop.ID?

    /// Nothing before it is known what to show, or the map would begin elsewhere and jump.
    @State private var fit: RoadFit?
    /// What that is for.
    @State private var fittedSight: Sight?
    /// The signs change their size and their sides together with it, once.
    @State private var fittedRest: RoadStage.Rest = .start
    /// What the map was last told to keep free, see `make(room:)`.
    @State private var room: Room?
    @State private var shows = 0
    @State private var rests = 0
    /// How often the map has moved, and the part of the world that it showed last. Nothing is drawn from them.
    @State private var moves = 0
    @State private var shown = MKMapRect.null
    @State private var aim = RoadAim()
    @State private var position: MapCameraPosition = .automatic
    /// A person has moved the map since it was fitted, and where the sheet was then.
    @State private var isMoved = false
    @State private var fittedEdge: CGFloat = 0
    /// A finger moves the map, or it still runs on. The sheet has got another edge meanwhile.
    @State private var isHeld = false
    @State private var isLate = false
    @State private var sizes: [RoadStop.ID: CGSize] = [:]
    @State private var arrangement = RoadArrangement()
    /// Where the blue dot is while it goes from stop to stop.
    @State private var share = 0.0
    @State private var isUnderWay = false
    @State private var hops = 0
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.drive == other.drive && one.ends == other.ends && one.here == other.here && one.rest == other.rest
            && one.stage == other.stage && one.palette == other.palette
    }

    var body: some View {
        ZStack {
            // Without a group of its own: that would keep new margins from the map.
            if fit != nil { map }
        }
        .frame(width: stage.size.width, height: stage.size.height)
        .overlay { if let drive { overMap(drive).environment(\.layoutDirection, .leftToRight) } }
        .background {
            if let drive {
                RoadSignMeasures(
                    drive: drive, isSmall: stage.hasSmallSigns(fittedRest), palette: palette, sizes: $sizes)
            }
        }
        .onLastChange(of: Frame(sight: sight, edge: edge)) { old, new in
            if fit == nil || old?.sight != new.sight || (new.edge < fittedEdge - 0.5 && !isMoved) {
                make(room: free)
                show()
            } else if isHeld {
                // The map is not taken from under a finger.
                isLate = true
            } else {
                make(room: free)
            }
        }
        .onLastChange(of: drive.map { Way(road: $0.trip.road, read: $0.read) }) { old, new in
            go(from: old ?? nil, to: new)
        }
    }

    private var map: some View {
        Map(position: $position, interactionModes: [.pan, .zoom]) {
            if let drive {
                RoadLines(
                    drive: drive, trace: trace, number: arrangement.traces, fit: fit, palette: palette)
                stops(drive)
            } else {
                // As they will lie at the ends of the road.
                ForEach(spots.reversed(), id: \.self) { spot in
                    let name = Text(verbatim: spot.end.name)
                    Annotation(coordinate: CLLocationCoordinate2D(spot.coordinate), anchor: .center) {
                        ZStack {
                            if spot == spots.first {
                                RoadReadDot(palette: palette)
                            } else {
                                RoadDot(hazard: nil, isSmall: stage.hasSmallSigns(fittedRest), palette: palette)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(name)
                        .allowsHitTesting(false)
                    } label: {
                        name
                    }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        // Apple's mark and its legal text stand over the sheet, beside the frog.
        .safeAreaPadding(.leading, layoutRoom.minX)
        .safeAreaPadding(.trailing, stage.size.width - layoutRoom.maxX)
        .safeAreaPadding(.bottom, stage.size.height - layoutRoom.maxY)
        // They are there at once, also while a window turns: the map is fitted between them.
        .transaction(value: layoutRoom) { $0.animation = nil }
        .onTapGesture { finger in
            if drive != nil, let stop = marks.stop(at: finger) { asked = stop }
        }
        .onMapCameraChange(frequency: .continuous) { map in
            (moves, shown) = (moves + 1, map.rect)
            if position.positionedByUser, !isHeld { (isMoved, isHeld) = (true, true) }
            // It goes along points of the screen, which are others now.
            if isUnderWay { isUnderWay = false }
        }
        .onMapCameraChange(frequency: .onEnd) { map in
            if position.positionedByUser { isMoved = true }
            let isLate = isLate
            (isHeld, self.isLate) = (false, false)
            shown = map.rect
            settle()
            if isLate { make(room: free) }
        }
    }

    // MARK: What lies on it

    /// Taps end at the map, which knows the nearest of them, and voices read them in the order of the road, see
    /// `RoadStopVoices`.
    @MapContentBuilder private func stops(_ drive: RoadDrive) -> some MapContent {
        ForEach(drive.stops.filter { $0.id != drive.read || isUnderWay }) { stop in
            Annotation(coordinate: CLLocationCoordinate2D(stop.stop.coordinate), anchor: .center) {
                RoadDot(hazard: stop.reading?.hazard, isSmall: stage.hasSmallSigns(fittedRest), palette: palette)
                    .modifier(OnlySeen())
            } label: {
                Text(verbatim: drive.name(of: stop.stop))
            }
        }
        .annotationTitles(.hidden)
        ForEach(drive.stops.filter { marks.signs[$0.id] != nil }) { stop in
            Annotation(
                coordinate: CLLocationCoordinate2D(stop.stop.coordinate),
                anchor: RoadStandingSign.anchor(stop.id, marks)
            ) {
                RoadStandingSign(
                    drive: drive, stop: stop, marks: marks, isSmall: stage.hasSmallSigns(fittedRest), palette: palette)
                    .environment(\.layoutDirection, direction)
                    .modifier(OnlySeen())
            } label: {
                Text(verbatim: drive.name(of: stop.stop))
            }
        }
        .annotationTitles(.hidden)
        if let read = drive.stops.first(where: { $0.id == drive.read }) {
            Annotation(coordinate: CLLocationCoordinate2D(read.stop.coordinate), anchor: .center) {
                RoadReadDot(palette: palette).opacity(isUnderWay ? 0 : 1).modifier(OnlySeen())
            } label: {
                Text(verbatim: drive.name(of: read.stop))
            }
            .annotationTitles(.hidden)
        }
    }

    @ViewBuilder private func overMap(_ drive: RoadDrive) -> some View {
        if let fit {
            RoadTravel(share: share, road: drive.trip.road, fit: fit, palette: palette)
                .opacity(isUnderWay ? 1 : 0)
                // The dot of the map may come a moment later, so this one goes slowly.
                .animation(isUnderWay ? nil : .linear(duration: 0.15), value: isUnderWay)
            RoadStopVoices(drive: drive, marks: marks, foot: stage.map(edge: edge).maxY, asked: $asked)
        }
    }

    // MARK: What it shows

    /// Without a road: its two ends, or where the person is.
    private var spots: [RoadPageState.Spot] {
        ends.isEmpty ? here.map { [RoadPageState.Spot(end: .here, coordinate: $0)] } ?? [] : ends
    }

    /// What the map is fitted to anew. The time of leaving is not in it.
    private struct Sight: Equatable {
        let road: Road?
        let spots: [Coordinate]
        let rest: RoadStage.Rest
        let size: CGSize
        let head: CGFloat
    }

    private struct Frame: Equatable {
        let sight: Sight
        let edge: CGFloat
    }

    private var sight: Sight {
        Sight(
            road: drive?.trip.road, spots: drive == nil ? spots.map(\.coordinate) : [], rest: seenRest,
            size: stage.size, head: stage.headFoot)
    }

    /// While one types the map stands as it was: the sheet covers all of it but a strip.
    private var seenRest: RoadStage.Rest { rest == .typing ? .start : rest }
    private var edge: CGFloat { stage.edge(rest) }
    /// From the left, as the map itself counts.
    private var free: CGRect {
        stage.onScreen(RoadCamera.free(edge: edge, in: stage), isMirrored: direction == .rightToLeft)
    }

    private struct Room: Equatable {
        let frame: CGRect
        let window: CGSize
    }

    /// In a window of another size the last one counts no more.
    private var kept: CGRect {
        if let room, room.window == stage.size { room.frame } else { free }
    }
    /// The same from the leading side.
    private var layoutRoom: CGRect { stage.onScreen(kept, isMirrored: direction == .rightToLeft) }

    /// The sheet leaves the map another room, but the same is to stay in its place. The map takes a new place before it
    /// takes new margins, so nothing may be on its way while they change: it would end in the room it had before.
    private func make(room frame: CGRect) {
        let new = Room(frame: frame, window: stage.size)
        guard room != new else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            room = new
            if let fit { position = .rect(RoadCamera.rect(fit, in: frame)) }
        }
    }

    private func show() {
        let isFirst = fit == nil, rest = rest, free = free, sight = sight
        let isResized = fittedSight?.size != sight.size
        let next = RoadCamera.fit(
            road: drive?.trip.road, ends: ends.map(\.coordinate), here: here, rest: seenRest, in: stage,
            isMirrored: direction == .rightToLeft)
        (isMoved, isHeld, isLate, fittedEdge) = (false, false, false, edge)
        shows += 1
        let turn = shows
        guard !isFirst else {
            (fit, fittedSight, fittedRest) = (next, sight, rest)
            position = .rect(RoadCamera.rect(next, in: free))
            return
        }
        Task {
            // The map has its new margins by then.
            try? await Task.sleep(for: .milliseconds(30))
            guard turn == shows else { return }
            (fit, fittedSight, fittedRest, aim) = (next, sight, rest, RoadAim())
            // The window has a motion of its own then.
            withAnimation(reduceMotion || isResized ? nil : .smooth(duration: 0.4)) {
                position = .rect(RoadCamera.rect(next, in: kept))
            }
        }
    }

    /// The map says that it rests. It says so too when it has only just been sent somewhere: what counts is what it
    /// shows once it no longer moves.
    private func settle() {
        rests += 1
        // A person's finger leaves it where it is.
        if position.positionedByUser { return judge() }
        let turn = rests
        Task {
            var last: Int
            repeat {
                last = moves
                try? await Task.sleep(for: .milliseconds(100))
            } while last != moves
            if turn == rests { judge() }
        }
    }

    private func judge() {
        // In a window of another size it tells at first what does not count any more.
        guard let fit, fittedSight == sight,
            let seen = RoadCamera.fit(showing: shown, in: kept, start: fit.start)
        else { return }
        switch aim.answer(isRight: seen.isLike(fit, in: kept), byPerson: position.positionedByUser) {
        case .right: break
        case .taken: self.fit = seen
        case .again:
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                position = .rect(RoadCamera.rect(fit, in: kept, again: aim.asks))
            }
        }
    }

    // MARK: Signs

    private var question: RoadMarks.Question? {
        guard let drive, let fit else { return nil }
        return RoadMarks.Question(
            drive: drive, fit: fit, signs: sizes, stage: stage, rest: fittedRest, isMirrored: direction == .rightToLeft)
    }

    private var trace: RoadTrace? { arrangement.answer(question).trace }
    private var marks: RoadMarks { arrangement.answer(question).marks }

    // MARK: The blue dot

    private struct Way: Equatable {
        let road: Road
        let read: RoadStop.ID
    }

    private func go(from old: Way?, to new: Way?) {
        guard let new, let stop = drive?.stops.first(where: { $0.id == new.read }) else { return }
        guard let old, old.road == new.road, old.read != new.read, !reduceMotion else {
            (share, isUnderWay) = (stop.stop.share, false)
            return
        }
        hops += 1
        let hop = hops
        isUnderWay = true
        withAnimation(.smooth(duration: 0.33), completionCriteria: .logicallyComplete) {
            share = stop.stop.share
        } completion: {
            // Another stop may be on its way by then.
            if hop == hops { isUnderWay = false }
        }
    }
}

/// Where the signs stand, worked out once for each question while the map is made. So the map never shows those of
/// another one, however many answers come in a frame.
@MainActor
private final class RoadArrangement {
    private var question: RoadMarks.Question?
    private(set) var trace: RoadTrace?
    /// How many there were, that one among them.
    private(set) var traces = 0
    private(set) var marks = RoadMarks()

    func answer(_ new: RoadMarks.Question?) -> RoadArrangement {
        guard new != question else { return self }
        question = new
        guard let new else {
            (trace, marks) = (nil, RoadMarks())
            return self
        }
        let road = new.drive.trip.road, level = RoadTrace.level(new.fit)
        let trace: RoadTrace
        if let last = self.trace, last.level == level, last.road == road {
            trace = last
        } else {
            trace = RoadTrace(road, level: level)
            traces += 1
        }
        (self.trace, marks) = (trace, RoadMarks(new, trace: trace))
        return self
    }
}

/// The road in the colours of its weather, over a line that is a little wider.
private struct RoadLines: MapContent {
    let drive: RoadDrive
    let trace: RoadTrace?
    /// Which trace that is.
    let number: Int
    let fit: RoadFit?
    let palette: Palette

    var body: some MapContent {
        if let trace, let fit, trace.road == drive.trip.road {
            let ground = RoadLayer.Ground(
                trace: number, start: fit.start, isDark: palette.isDark, hasOutline: palette.outline != nil)
            ForEach(RoadLayer.all(of: drive, on: ground), id: \.self) { layer in
                let look = look(layer.kind, trace)
                MapPolyline(
                    points: look.points.map { RoadCamera.point(fit.world(of: $0)) }, contourStyle: .straight)
                    .stroke(
                        look.color, style: StrokeStyle(lineWidth: look.width, lineCap: .round, lineJoin: .round))
                    .mapOverlayLevel(level: .aboveLabels)
            }
        }
    }

    private func look(
        _ kind: RoadLayer.Kind, _ trace: RoadTrace
    ) -> (points: [RoadPoint], color: Color, width: CGFloat) {
        switch kind {
        case .outline: (trace.points, Color(palette.outline ?? palette.ink), RoadRoute.outline)
        case .casing: (trace.points, palette.roadCasing, RoadRoute.casing)
        case .stretch(let piece): (trace.points(in: piece.shares), palette.road(piece.hazard), RoadRoute.line)
        }
    }
}

/// Neither a finger nor a voice ends at it.
private struct OnlySeen: ViewModifier {
    func body(content: Content) -> some View { content.allowsHitTesting(false).accessibilityHidden(true) }
}

extension CLLocationCoordinate2D {
    fileprivate init(_ place: Coordinate) { self.init(latitude: place.latitude, longitude: place.longitude) }
}
