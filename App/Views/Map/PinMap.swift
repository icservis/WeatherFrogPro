import MapKit
import SwiftUI
import WeatherFrogKit

/// The map on a raised sheet, with the places of the list and the pin, and the low form over its foot.
/// In a wide window it lies on the page's own sheet, see `WideMap`.
struct PinMap: View {
    let services: AppServices
    let window: WindowState
    let palette: Palette
    /// Somebody can see the window. Otherwise nothing is asked for the places.
    let isSeen: Bool
    let choose: (Place) -> Void
    /// The form has gone up over the sheet's title, which then has to go.
    @Binding var isOverTitle: Bool
    private let wide: WideMapStage?
    /// Without a place to start from, Europe.
    @State private var start: CLLocationCoordinate2D
    /// Of a map that goes on after the phone was turned.
    @State private var scale: Double?
    /// What it showed at first, in this width.
    @State private var opened: (sight: MapSight, width: CGFloat)?

    @State private var model: PinModel
    @State private var form = MapFormStand.usualHeight
    @State private var labels: [Place.ID: CGSize] = [:]
    @State private var sides: [Place.ID: LabelSide] = [:]
    @State private var isPinHidden = false
    @State private var id = UUID()
    /// The map is moved by itself in a wide window, with the arrow keys and on a Mac with a place that is dragged.
    /// Elsewhere it only learns with it that it stays, see `make(room:)`.
    @State private var position: MapCameraPosition?
    @State private var camera: MapCamera?
    /// `MapFormStand.rise` and `top` as the map knows them, while the mark is up.
    @State private var risen: (rise: CGFloat, top: CGFloat)?
    /// Where the last arrow key brings the middle of the map, and when it was pressed.
    @State private var lastKey: (goal: CLLocationCoordinate2D, time: ContinuousClock.Instant)?
    /// Where the place that is dragged was at first.
    @State private var hold: CGPoint?
    @FocusState private var isFocused: Bool
    /// It has the keys, but nobody has used one yet.
    @State private var isQuietlyFocused = false
    @Environment(\.keyboardOnSheet) private var keyboard
    @Environment(\.sheetHead) private var titleHead
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// About Europe across a phone. With less of them Apple's map shows no towns.
    private static let pointsPerDegree = 6.1
    /// Kept free at the sides and under the title. A `MapProxy` counts its points from inside of it.
    private var air: CGSize { CGSize(width: 9, height: risen?.top ?? head) }
    /// The title of a wide window is on the sky.
    private var head: CGFloat { wide == nil ? titleHead : MapFormStand.air }
    /// Covered at the end by the system's own bar and by a form that stands there.
    private var bar: CGFloat { wide.map { $0.formWidth + $0.stage.bar } ?? 0 }
    private var lead: CGFloat { wide?.stage.lead ?? 0 }
    /// From the left, as points are counted.
    private var left: CGFloat { air.width + (direction == .rightToLeft ? bar : lead) }

    init(
        services: AppServices, window: WindowState, start: Coordinate?, palette: Palette, isSeen: Bool,
        isOverTitle: Binding<Bool> = .constant(false), wide: WideMapStage? = nil, choose: @escaping (Place) -> Void
    ) {
        self.services = services
        self.window = window
        self.palette = palette
        self.isSeen = isSeen
        self.choose = choose
        _isOverTitle = isOverTitle
        self.wide = wide
        // A phone that was turned goes on with its pin, or else with what the map showed.
        let start = (window.pin?.marked ?? window.mapSight?.middle ?? start).map { CLLocationCoordinate2D($0) }
            ?? CLLocationCoordinate2D(latitude: 50, longitude: 12)
        _start = State(initialValue: start)
        let scale = window.mapSight?.pointsPerDegree
        _scale = State(initialValue: scale)
        _position = State(initialValue: wide.map { map in
            if let scale { return .region(Self.region(around: start, width: map.mapWidth, scale: scale)) }
            // So few of latitude that the width alone decides on the scale.
            return .region(MKCoordinateRegion(center: start, span: MKCoordinateSpan(
                latitudeDelta: 1, longitudeDelta: (map.mapWidth - 18) / WideMapStage.pointsPerDegree)))
        })
        let model = window.pin ?? PinModel(places: services.places, towns: services.towns)
        #if DEBUG
        // `-pinAt 48.21,16.37` for pictures, where the map cannot be tapped.
        let numbers = UserDefaults.standard.string(forKey: "pinAt")?.split(separator: ",").compactMap { Double($0) }
        if model.marked == nil, let numbers, numbers.count == 2 {
            model.mark(latitude: numbers[0], longitude: numbers[1])
        }
        #endif
        _model = State(initialValue: model)
    }

    var body: some View {
        GeometryReader { space in
            // The page gets shorter with the keyboard, the map must not. In a wide window none of them does.
            let size = CGSize(width: space.size.width, height: space.size.height + (wide == nil ? keyboard : 0))
            let stand = wide.map { MapFormStand(content: form, map: $0, keyboard: keyboard) } ?? MapFormStand(
                content: form, sheet: size.height, keyboard: keyboard, head: head,
                hasLargeText: typeSize.isAccessibilitySize)
            let middle = stand.middle(
                width: size.width, lead: lead, bar: bar, isRightToLeft: direction == .rightToLeft)
            MapReader { proxy in
                map(proxy, stand: stand, middle: middle, width: size.width)
                    // In its group the map hears of other margins only with another size.
                    .frame(width: size.width, height: size.height + (risen == nil ? 0 : 1))
                    .modifier(HeldStill())
                    // The map hides the light of the sheet it lies on.
                    .overlay { SheetEdge(palette: palette).accessibilityHidden(true) }
                    .overlay(alignment: .top) {
                        if wide != nil {
                            MapFocusRing(isOn: isFocused && !isQuietlyFocused, palette: palette)
                                .frame(height: max(0, size.height - stand.covered + Stage.corner))
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if wide?.isBeside ?? true {
                            RoundButton(
                                title: Text("Use the middle of the map"), symbol: "scope", symbolSize: 15,
                                palette: palette
                            ) {
                                mark(middle, proxy)
                            }
                            .padding(.trailing, bar + 16)
                            .padding(.bottom, stand.covered + 12)
                            .accessibilityHidden(wide == nil && stand.lift > 0)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        MapForm(
                            model: model, credit: services.credit.credit, stand: stand, palette: palette,
                            choose: choose, wide: wide, markMiddle: { mark(middle, proxy) }, content: $form)
                            .offset(y: -stand.lift)
                            .animation(wide != nil && reduceMotion ? nil : .smooth(duration: 0.38), value: stand.lift)
                            .modifier(ReadFirst(isOn: wide != nil))
                    }
                    .onChange(of: stand.rise) { make(room: stand, proxy, width: size.width) }
                    .onChange(of: arrangement(stand.covered + stand.rise, width: size.width), initial: true) {
                        arrange(proxy, stand: stand, width: size.width)
                    }
                    .onChange(of: stand.isOverTitle, initial: true) { isOverTitle = stand.isOverTitle }
            }
        }
        .background { measures }
        .onAppear { window.pin = model }
        .task(id: model.marked) {
            await model.describe()
            if case .set(let place) = model.step {
                AccessibilityNotification.Announcement(place.unnamedPinName()).post()
            }
        }
        .onChange(of: isSeen, initial: true) { services.listWeather.watch(id, isSeen) }
        // A pin that has just been kept wants its temperature.
        .onChange(of: services.places.all) { services.listWeather.refresh() }
        .onDisappear {
            model.keepName()
            services.listWeather.watch(id, false)
        }
    }

    private func map(_ proxy: MapProxy, stand: MapFormStand, middle: CGPoint, width: CGFloat) -> some View {
        Map(position: Binding { position ?? .region(first(width)) } set: { position = $0 }) { marks(proxy, middle) }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        // Apple's mark and its legal text stand over the form, the compass under the round button.
        .safeAreaPadding(.top, air.height)
        .safeAreaPadding(.bottom, stand.covered + (risen?.rise ?? 0) + MapFormStand.air)
        .safeAreaPadding(.horizontal, air.width)
        .safeAreaPadding(.leading, lead)
        .safeAreaPadding(.trailing, bar)
        .onTapGesture { point in
            #if os(macOS)
            // The arrow keys go to what was clicked. A field does not give them up by itself.
            if wide != nil { (isQuietlyFocused, isFocused) = (true, true) }
            #endif
            // A pin there could not be seen.
            guard !LabelSide.isPin(point, on: applesMark(stand, width)) else { return }
            mark(point, proxy)
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            camera = context.camera
            arrange(proxy, stand: stand, width: width)
            keepSight(proxy, middle: middle, width: width)
        }
        #if os(macOS)
        .pointerStyle(wide == nil ? nil : .rectSelection)
        #endif
        .background {
            if wide != nil {
                MapKeys { way in
                    isQuietlyFocused = false
                    // While the map is still on its way, from where the last key brings it. After that it may have been
                    // dragged or zoomed.
                    let now = ContinuousClock.now
                    let from = lastKey.flatMap { key in
                        MapStep.isOnItsWay(after: now - key.time) ? proxy.convert(key.goal, to: .local) : nil
                    }.map(outer) ?? middle
                    let goal = move(CGPoint(x: from.x + way.width, y: from.y + way.height), proxy, isSoft: true)
                    lastKey = goal.map { ($0, now) }
                }
                .focused($isFocused)
                .onAppear { (isQuietlyFocused, isFocused) = (true, true) }
                .onChange(of: isFocused) { if !isFocused { isQuietlyFocused = false } }
            }
        }
        #if DEBUG
        .overlay { if MapGround.isOn { ground(middle, stand: stand, width: width) } }
        #endif
    }

    @MapContentBuilder private func marks(_ proxy: MapProxy, _ middle: CGPoint) -> some MapContent {
        ForEach(places) { place in
            Annotation(
                coordinate: CLLocationCoordinate2D(place.coordinate),
                anchor: PlaceMark.anchor(sides[place.id] ?? .none, label: labels[place.id]?.width ?? 0)
            ) {
                placeMark(place)
                    #if os(macOS)
                    .modifier(MapHold(isOn: wide != nil) { way in drag(place, by: way, proxy, middle) })
                    #endif
            } label: {
                Text(verbatim: PlaceText.name(place))
            }
        }
        .annotationTitles(.hidden)
        if let marked = model.marked {
            Annotation(coordinate: CLLocationCoordinate2D(marked), anchor: .center) {
                PinDot(palette: palette).opacity(isPinHidden ? 0 : 1)
            } label: {
                Text("map.marker", comment: "Title under the marker on the map: a pin, a noun.")
            }
            .annotationTitles(.hidden)
        }
    }

    private func placeMark(_ place: Place) -> PlaceMark {
        PlaceMark(
            place: place, weather: services.listWeather.rows[place.id], side: sides[place.id] ?? .none,
            palette: palette, isWide: wide != nil, isMissing: wide != nil && isMissing(place)
        ) { choose(place) }
    }

    private func isMissing(_ place: Place) -> Bool {
        if case .failed = services.listWeather.statuses[place.id] { true } else { false }
    }

    /// The pin itself is drawn as the pin.
    private var places: [Place] { services.places.all.filter { !model.isPin($0) } }

    private func mark(_ point: CGPoint, _ proxy: MapProxy) {
        guard let spot = spot(at: point, proxy) else { return }
        model.mark(latitude: spot.latitude, longitude: spot.longitude)
    }

    private func spot(at point: CGPoint, _ proxy: MapProxy) -> CLLocationCoordinate2D? {
        proxy.convert(CGPoint(x: point.x - left, y: point.y - air.height), from: .local)
    }

    /// On the whole map, from its corner.
    private func outer(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x + left, y: point.y + air.height) }

    private func point(of coordinate: Coordinate, _ proxy: MapProxy) -> CGPoint? {
        proxy.convert(CLLocationCoordinate2D(coordinate), to: .local).map(outer)
    }

    // MARK: What the map shows

    /// Only the width decides on the scale.
    private static func region(
        around middle: CLLocationCoordinate2D, width: CGFloat, scale: Double
    ) -> MKCoordinateRegion {
        let long = min(360, (width - 18) / scale)
        return MKCoordinateRegion(
            center: middle, span: MKCoordinateSpan(latitudeDelta: long / 100, longitudeDelta: long))
    }

    /// For the map that takes its place when the phone is turned. One that nobody has moved begins anew there.
    private func keepSight(_ proxy: MapProxy, middle: CGPoint, width: CGFloat) {
        guard let sight = sight(proxy, middle: middle) else { return }
        guard let opened, opened.width == width else { return opened = (sight, width) }
        if !sight.isLike(opened.sight) { window.mapSight = sight }
    }

    /// The scale is measured along a line, for the map may have been turned.
    private func sight(_ proxy: MapProxy, middle: CGPoint) -> MapSight? {
        guard let spot = spot(at: middle, proxy),
              let start = self.spot(at: CGPoint(x: middle.x - 50, y: middle.y), proxy).map(MKMapPoint.init),
              let end = self.spot(at: CGPoint(x: middle.x + 50, y: middle.y), proxy).map(MKMapPoint.init),
              let place = Coordinate(
                latitude: spot.latitude, longitude: spot.longitude.remainder(dividingBy: 360))
        else { return nil }
        let world = MKMapSize.world.width
        let length = hypot((end.x - start.x).remainder(dividingBy: world), end.y - start.y)
        return length > 0 ? MapSight(middle: place, pointsPerDegree: 100 / (length / world * 360)) : nil
    }

    /// Where nothing else is known, before anybody has moved it.
    private func first(_ width: CGFloat) -> MKCoordinateRegion {
        scale.map { Self.region(around: start, width: width, scale: $0) } ?? MKCoordinateRegion(
            center: start, span: MKCoordinateSpan(latitudeDelta: 10, longitudeDelta: width / Self.pointsPerDegree))
    }

    // MARK: Moving the map

    /// Apple's mark goes over a form that has come up, and the map stays: what lies in the middle of the new room is
    /// told to be there. With new margins alone it would bring what it showed into them.
    private func make(room stand: MapFormStand, _ proxy: MapProxy, width: CGFloat) {
        let middle = stand.middle(width: width, lead: lead, bar: bar, isRightToLeft: direction == .rightToLeft)
        let goal = spot(at: CGPoint(x: middle.x, y: stand.roomMiddle), proxy)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            risen = stand.rise > 0 ? (stand.rise, stand.top) : nil
            if let goal, let camera { position = .camera(Self.camera(camera, over: goal)) }
        }
    }

    /// The same scale at another latitude.
    private static func camera(_ camera: MapCamera, over goal: CLLocationCoordinate2D) -> MapCamera {
        let distance = MapStep.distance(camera.distance, from: camera.centerCoordinate.latitude, to: goal.latitude)
        return MapCamera(centerCoordinate: goal, distance: distance, heading: camera.heading, pitch: camera.pitch)
    }

    /// Brings what lies at a point to the middle, in the scale the map has.
    @discardableResult
    private func move(_ point: CGPoint, _ proxy: MapProxy, isSoft: Bool) -> CLLocationCoordinate2D? {
        guard var goal = spot(at: point, proxy), let camera else { return nil }
        goal.latitude = MapStep.latitude(goal.latitude)
        withAnimation(isSoft && !reduceMotion ? .easeOut(duration: MapStep.duration) : nil) {
            position = .camera(Self.camera(camera, over: goal))
        }
        return goal
    }

    /// The place stays under the pointer. Without a way the drag is over.
    private func drag(_ place: Place, by way: CGSize?, _ proxy: MapProxy, _ middle: CGPoint) {
        guard let way else {
            hold = nil
            return
        }
        guard let now = point(of: place.coordinate, proxy) else { return }
        let first = hold ?? now
        hold = first
        move(
            CGPoint(x: middle.x + now.x - first.x - way.width, y: middle.y + now.y - first.y - way.height), proxy,
            isSoft: false)
    }

    private func applesMark(_ stand: MapFormStand, _ width: CGFloat) -> CGRect {
        stand.applesMark(width: width, lead: lead, isRightToLeft: direction == .rightToLeft)
    }

    // MARK: Labels

    /// What decides on which side they stand, beside the map itself.
    private struct Arrangement: Hashable {
        let labels: [Place.ID: CGSize]
        let places: [Place.ID]
        let pin: Coordinate?
        let covered: CGFloat
        let head: CGFloat
        let width: CGFloat
    }

    private func arrangement(_ covered: CGFloat, width: CGFloat) -> Arrangement {
        Arrangement(
            labels: labels, places: places.map(\.id), pin: model.marked, covered: covered, head: head, width: width)
    }

    private func arrange(_ proxy: MapProxy, stand: MapFormStand, width: CGFloat) {
        #if DEBUG
        let ground = MapGround.isOn ? ground(stand, width: width) : nil
        func point(of coordinate: Coordinate, _ proxy: MapProxy) -> CGPoint? {
            ground?.point(of: coordinate) ?? self.point(of: coordinate, proxy)
        }
        #endif
        let spots = places.compactMap { place -> PlaceSpot<Place.ID>? in
            guard let label = labels[place.id],
                  let point = point(of: place.coordinate, proxy) else { return nil }
            return PlaceSpot(id: place.id, point: point, label: label)
        }
        let pin = model.marked.flatMap { point(of: $0, proxy) }
        let mark = applesMark(stand, width)
        isPinHidden = pin.map { LabelSide.isPin($0, on: mark) } ?? false
        sides = LabelSide.sides(
            of: spots, pin: pin,
            free: wide?.taken(covered: stand.covered, isRightToLeft: direction == .rightToLeft) ?? [
                CGRect(x: 0, y: 0, width: width, height: head),
                stand.roundButton(width: width, isRightToLeft: direction == .rightToLeft),
            ],
            mark: mark, width: width)
    }

    /// The labels out of sight, to know their room before they stand on the map.
    private var measures: some View {
        ZStack {
            ForEach(places) { place in
                PlaceMarkLabel(
                    place: place, weather: services.listWeather.rows[place.id], palette: palette, isWide: wide != nil)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { labels[place.id] = $0 }
            }
        }
        .hidden()
        .accessibilityHidden(true)
    }

    // MARK: Pictures

    #if DEBUG
    private func ground(_ stand: MapFormStand, width: CGFloat) -> MapGround? {
        Coordinate(latitude: start.latitude, longitude: start.longitude).map {
            MapGround(
                start: $0, middle: stand.middle(
                    width: width, lead: lead, bar: bar, isRightToLeft: direction == .rightToLeft),
                pointsPerDegree: wide == nil ? Self.pointsPerDegree : WideMapStage.pointsPerDegree)
        }
    }

    /// What lies on the map as it was opened, and the room that is kept for Apple.
    @ViewBuilder private func ground(_ middle: CGPoint, stand: MapFormStand, width: CGFloat) -> some View {
        if let ground = ground(stand, width: width) {
            let mark = applesMark(stand, width)
            let taken = wide?.taken(covered: stand.covered, isRightToLeft: direction == .rightToLeft) ?? []
            ZStack(alignment: .topLeading) {
                Color(LinearColor(hex: palette.isDark ? 0x2b3640 : 0xd3dfe4))
                ForEach(Array(([mark] + taken).enumerated()), id: \.offset) { _, room in
                    Rectangle()
                        .strokeBorder(Color(palette.ink2), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .frame(width: room.width, height: room.height)
                        .offset(x: room.minX, y: room.minY)
                }
                ForEach(places) { place in
                    let side = sides[place.id] ?? .none
                    let anchor = PlaceMark.anchor(side, label: labels[place.id]?.width ?? 0)
                    let long = side == .none || side == .hidden
                        ? 0 : PlaceMark.target / 2 + LabelSide.gap + (labels[place.id]?.width ?? 0)
                    let point = ground.point(of: place.coordinate)
                    placeMark(place)
                        .fixedSize()
                        .position(x: point.x + (0.5 - anchor.x) * long, y: point.y)
                }
                if let marked = model.marked {
                    PinDot(palette: palette)
                        .opacity(isPinHidden ? 0 : 1)
                        .position(ground.point(of: marked))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }
    #endif
}

/// In a wide window the form is read before the places on the map, which may be many.
private struct ReadFirst: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            content.accessibilityElement(children: .contain).accessibilitySortPriority(1)
        } else {
            content
        }
    }
}

/// Keeps the map in its place in the window while the sheet comes, goes or is pulled, which only uncovers it.
/// MapKit counts what lies past the window's foot as covered, and a map that moved there would change its scale. In a
/// group of its own, or the way of the sheet would leave it only the room between its margins.
struct HeldStill: ViewModifier {
    @Environment(\.sheetDrop) private var drop

    func body(content: Content) -> some View { content.geometryGroup().offset(y: -drop) }
}

extension CLLocationCoordinate2D {
    fileprivate init(_ point: Coordinate) {
        self.init(latitude: point.latitude, longitude: point.longitude)
    }
}
