import MapKit
import SwiftUI
import WeatherFrogKit

/// The map on a raised sheet, with the places of the list and the pin, and the low form over its foot.
struct PinMap: View {
    let services: AppServices
    let palette: Palette
    let choose: (Place) -> Void
    /// The form has gone up over the sheet's title, which then has to go.
    @Binding var isOverTitle: Bool
    /// Without a place to start from, Europe.
    private let start: CLLocationCoordinate2D

    @State private var model: PinModel
    @State private var form = MapFormStand.usualHeight
    @State private var labels: [Place.ID: CGSize] = [:]
    @State private var sides: [Place.ID: LabelSide] = [:]
    @State private var isPinHidden = false
    @State private var id = UUID()
    @Environment(\.keyboardOnSheet) private var keyboard
    @Environment(\.sheetHead) private var head
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var direction

    /// About Europe across a phone. With less of them Apple's map shows no towns.
    private static let pointsPerDegree = 6.1
    /// Kept free at the sides and under the title. A `MapProxy` counts its points from inside of it.
    private var air: CGSize { CGSize(width: 9, height: head) }

    init(
        services: AppServices, start: Coordinate?, palette: Palette, isOverTitle: Binding<Bool>,
        choose: @escaping (Place) -> Void
    ) {
        self.services = services
        self.palette = palette
        self.choose = choose
        _isOverTitle = isOverTitle
        self.start = start.map { CLLocationCoordinate2D($0) } ?? CLLocationCoordinate2D(latitude: 50, longitude: 12)
        let model = PinModel(places: services.places, towns: services.towns)
        #if DEBUG
        // `-pinAt 48.21,16.37` for pictures, where the map cannot be tapped.
        let numbers = UserDefaults.standard.string(forKey: "pinAt")?.split(separator: ",").compactMap { Double($0) }
        if let numbers, numbers.count == 2 { model.mark(latitude: numbers[0], longitude: numbers[1]) }
        #endif
        _model = State(initialValue: model)
    }

    var body: some View {
        GeometryReader { space in
            // The page gets shorter with the keyboard, the map must not.
            let size = CGSize(width: space.size.width, height: space.size.height + keyboard)
            let stand = MapFormStand(
                content: form, sheet: size.height, keyboard: keyboard, head: head,
                hasLargeText: typeSize.isAccessibilitySize)
            MapReader { proxy in
                map(proxy, stand: stand, width: size.width)
                    .frame(width: size.width, height: size.height)
                    .modifier(HeldStill())
                    // The map hides the light of the sheet it lies on.
                    .overlay { SheetEdge(palette: palette).accessibilityHidden(true) }
                    .overlay(alignment: .bottomTrailing) {
                        RoundButton(
                            title: Text("Use the middle of the map"), symbol: "scope", symbolSize: 15,
                            palette: palette
                        ) {
                            mark(stand.middle(width: size.width), proxy)
                        }
                        .padding(.trailing, 16)
                        .padding(.bottom, stand.covered + 12)
                        .accessibilityHidden(stand.lift > 0)
                    }
                    .overlay(alignment: .bottom) {
                        MapForm(
                            model: model, credit: services.credit.credit, stand: stand, palette: palette,
                            choose: choose, content: $form)
                            .offset(y: -stand.lift)
                            .animation(.smooth(duration: 0.38), value: stand.lift)
                    }
                    .onChange(of: arrangement(stand.covered), initial: true) {
                        arrange(proxy, stand: stand, width: size.width)
                    }
                    .onChange(of: stand.isOverTitle, initial: true) { isOverTitle = stand.isOverTitle }
            }
        }
        .background { measures }
        .task(id: model.marked) {
            await model.describe()
            if case .set(let place) = model.step {
                AccessibilityNotification.Announcement(place.unnamedPinName()).post()
            }
        }
        .onAppear { services.listWeather.watch(id, true) }
        // A pin that has just been kept wants its temperature.
        .onChange(of: services.places.all) { services.listWeather.refresh() }
        .onDisappear {
            model.keepName()
            services.listWeather.watch(id, false)
        }
    }

    private func map(_ proxy: MapProxy, stand: MapFormStand, width: CGFloat) -> some View {
        // Only read once: told again, the map would set itself anew and jump.
        let region = MKCoordinateRegion(
            center: start,
            span: MKCoordinateSpan(latitudeDelta: 10, longitudeDelta: width / Self.pointsPerDegree))
        return Map(initialPosition: .region(region)) {
            ForEach(places) { place in
                let side = sides[place.id] ?? .none
                Annotation(
                    coordinate: CLLocationCoordinate2D(place.coordinate),
                    anchor: PlaceMark.anchor(side, label: labels[place.id]?.width ?? 0)
                ) {
                    PlaceMark(
                        place: place, weather: services.listWeather.rows[place.id], side: side, palette: palette
                    ) { choose(place) }
                } label: {
                    Text(verbatim: PlaceText.name(place))
                }
            }
            .annotationTitles(.hidden)
            if let marked = model.marked {
                Annotation(coordinate: CLLocationCoordinate2D(marked), anchor: .center) {
                    PinDot().opacity(isPinHidden ? 0 : 1)
                } label: {
                    Text("map.marker", comment: "Title under the marker on the map: a pin, a noun.")
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
        // Apple's mark and its legal text stand over the form, the compass under the round button.
        .safeAreaPadding(.top, air.height)
        .safeAreaPadding(.bottom, stand.covered + MapFormStand.air)
        .safeAreaPadding(.horizontal, air.width)
        .onTapGesture { point in
            // A pin there could not be seen.
            guard !LabelSide.isPin(point, on: applesMark(stand, width)) else { return }
            mark(point, proxy)
        }
        .onMapCameraChange(frequency: .onEnd) { _ in arrange(proxy, stand: stand, width: width) }
    }

    /// The pin itself is drawn as the pin.
    private var places: [Place] { services.places.all.filter { !model.isPin($0) } }

    private func mark(_ point: CGPoint, _ proxy: MapProxy) {
        let inner = CGPoint(x: point.x - air.width, y: point.y - air.height)
        guard let spot = proxy.convert(inner, from: .local) else { return }
        model.mark(latitude: spot.latitude, longitude: spot.longitude)
    }

    /// On the whole map, from its corner.
    private func point(of coordinate: Coordinate, _ proxy: MapProxy) -> CGPoint? {
        proxy.convert(CLLocationCoordinate2D(coordinate), to: .local).map {
            CGPoint(x: $0.x + air.width, y: $0.y + air.height)
        }
    }

    private func applesMark(_ stand: MapFormStand, _ width: CGFloat) -> CGRect {
        stand.applesMark(width: width, isRightToLeft: direction == .rightToLeft)
    }

    // MARK: Labels

    /// What decides on which side they stand, beside the map itself.
    private struct Arrangement: Hashable {
        let labels: [Place.ID: CGSize]
        let places: [Place.ID]
        let pin: Coordinate?
        let covered: CGFloat
        let head: CGFloat
    }

    private func arrangement(_ covered: CGFloat) -> Arrangement {
        Arrangement(
            labels: labels, places: places.map(\.id), pin: model.marked, covered: covered, head: head)
    }

    private func arrange(_ proxy: MapProxy, stand: MapFormStand, width: CGFloat) {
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
            free: [
                CGRect(x: 0, y: 0, width: width, height: head),
                stand.roundButton(width: width, isRightToLeft: direction == .rightToLeft),
            ],
            mark: mark, width: width)
    }

    /// The labels out of sight, to know their room before they stand on the map.
    private var measures: some View {
        ZStack {
            ForEach(places) { place in
                PlaceMarkLabel(place: place, weather: services.listWeather.rows[place.id], palette: palette)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { labels[place.id] = $0 }
            }
        }
        .hidden()
        .accessibilityHidden(true)
    }
}

/// Keeps the map in its place in the window while the sheet comes, goes or is pulled, which only uncovers it.
/// MapKit counts what lies past the window's foot as covered, and a map that moved there would change its scale.
private struct HeldStill: ViewModifier {
    @Environment(\.sheetDrop) private var drop

    func body(content: Content) -> some View { content.offset(y: -drop) }
}

extension CLLocationCoordinate2D {
    fileprivate init(_ point: Coordinate) {
        self.init(latitude: point.latitude, longitude: point.longitude)
    }
}
