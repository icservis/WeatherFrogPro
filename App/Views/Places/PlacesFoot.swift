import SwiftUI
import WeatherFrogKit

/// The low sheet over the end of the list: the search, the two other ways to a place, and a pin's new name.
struct PlacesFoot: View {
    let services: AppServices
    let window: WindowState
    let look: PhoneLook
    let size: CGSize
    let safeTop: CGFloat
    /// From the safe area down to the first strip.
    let headHeight: CGFloat
    /// Of the window's lower edge, with the keyboard.
    let inset: CGFloat
    let hasHere: Bool
    /// He sits on this sheet, for lack of a strip.
    let hasFrog: Bool
    /// What it covers of the list while nobody types.
    @Binding var restHeight: CGFloat
    let find: (Place) -> Void
    let openHere: () -> Void

    @State private var search: TownSearch
    @State private var answer: TownAnswer?
    /// The search as it was when the page began to go, which takes it along.
    @State private var wasFinding = false
    /// "Use my location" was tapped here, so its weather opens once it is found.
    @State private var isAskingHere = false
    /// As high as their words.
    @State private var fieldHeight: CGFloat = 54
    @State private var waysHeight: CGFloat = 44
    @FocusState private var isTyping: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        services: AppServices, window: WindowState, look: PhoneLook, size: CGSize, safeTop: CGFloat,
        headHeight: CGFloat, inset: CGFloat, hasHere: Bool, hasFrog: Bool, restHeight: Binding<CGFloat>,
        find: @escaping (Place) -> Void, openHere: @escaping () -> Void
    ) {
        self.services = services
        self.window = window
        self.look = look
        self.size = size
        self.safeTop = safeTop
        self.headHeight = headHeight
        self.inset = inset
        self.hasHere = hasHere
        self.hasFrog = hasFrog
        _restHeight = restHeight
        self.find = find
        self.openHere = openHere
        _search = State(initialValue: TownSearch(towns: services.towns))
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            sheet
                // After the list, and all of it together.
                .accessibilityElement(children: .contain)
                .background {
                    // Longer than the window, so that its end stays out of sight when it moves.
                    PaperSheet(palette: look.palette).padding(.bottom, -80)
                }
                .overlay(alignment: .topTrailing) { if hasFrog { frog } }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    if !isBusy { restHeight = height }
                }
        }
        .frame(width: size.width, height: size.height)
        .animation(move, value: answer)
        .animation(move, value: isBusy)
        .onChange(of: search.outcome) { answer = .after(answer, of: search) }
        .onChange(of: isTyping) {
            if isTyping {
                window.isFinding = true
            } else if search.text.isEmpty, window.renaming == nil {
                window.isFinding = false
            }
        }
        // A place was renamed during a search, which goes on.
        .onChange(of: window.renaming) { if window.renaming == nil, window.isFinding { isTyping = true } }
        // Not while the page is still on its way: the keyboard would come up through it.
        .onChange(of: window.isFinding && !window.isTurning) { _, isFinding in
            if isFinding { isTyping = true }
        }
        .task {
            await ScreenTurn.end()
            if window.isFinding, !window.isTurning, !window.isShowingMap, !window.isShowingRoad { isTyping = true }
        }
        .onAppear { if window.isFinding { search.text = window.findWords } }
        .onChange(of: search.text) { if window.isFinding { window.findWords = search.text } }
        .onChange(of: window.isFinding, initial: true) {
            if window.isFinding { wasFinding = true } else { isTyping = false }
        }
        .onChange(of: isFinding) {
            guard !isFinding else { return }
            wasFinding = false
            search.text = ""
        }
        .onChange(of: hasHere) {
            // Whoever has begun something else meanwhile is not taken away from it.
            if hasHere, isAskingHere, window.isListAtRest { openHere() }
            isAskingHere = false
        }
    }

    private var isFinding: Bool { window.isFinding || wasFinding && !window.showsPlaces }
    private var isBusy: Bool { isFinding || window.renaming != nil }
    private var move: Animation? { reduceMotion ? nil : .timingCurve(0.25, 0.85, 0.3, 1, duration: 0.38) }
    private var hasKeyboard: Bool { inset > 100 }
    /// Over the keyboard of a phone on its side the towns need the air around them.
    private var isTight: Bool { hasKeyboard && size.height < 480 }
    private var top: CGFloat { isTight ? 8 : 20 }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            #if SAMPLE_WEATHER
            SampleLabel()
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .padding(.top, -6)
                .padding(.bottom, 12)
            #endif
            if let renaming = window.renaming {
                FootScroll(room: size.height - limit - own, last: 0) {
                    RenameForm(
                        pin: renaming, places: services.places, palette: look.palette, typed: window.newName,
                        isCovered: window.isShowingSettings || window.isShowingRoad,
                        remember: { window.newName = $0 }
                    ) { window.renaming = nil }
                }
                .id(renaming.id)
            } else {
                finder
            }
        }
        .padding(.top, top)
        .padding(.horizontal, Stage.margin)
        .padding(.bottom, end)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    @ViewBuilder private var finder: some View {
        @Bindable var search = search
        if isFinding, let answer {
            TownAnswers(
                answer: answer, pinned: Set(services.places.book.pinned.map(\.id)), palette: look.palette,
                room: roomForTowns, choose: find, pin: { services.places.pin($0) }, showMap: showMap)
        }
        if !isFinding, let sentence = way.sentence {
            FootScroll(room: roomForSentence, last: .infinity) {
                Text(sentence)
                    .foregroundStyle(Color(look.palette.ink2))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .dynamicTypeSize(...Self.largestSize)
            .padding(.bottom, 12)
        }
        SheetField(
            prompt: Text("Find a town"), text: $search.text, symbol: "magnifyingglass", palette: look.palette)
            .focused($isTyping)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fieldHeight = $0 }
            .submitLabel(.search)
            .onSubmit { if case .found(let hits) = answer, let best = hits.first { find(best.place) } }
        if !isFinding {
            ways
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { waysHeight = $0 }
                .padding(.top, 6)
        }
    }

    // MARK: How high it may get

    private var end: CGFloat { hasKeyboard ? inset + (isTight ? 8 : 16) : max(16, inset - 6) }

    /// What it needs without anything on it.
    private var own: CGFloat {
        #if SAMPLE_WEATHER
        top + 32 + end
        #else
        top + end
        #endif
    }

    /// Under the clock, with the frog if he sits on it.
    private var limit: CGFloat { safeTop + (hasFrog ? PlacesPlan.frogRise : isTight ? 0 : 8) }

    /// Up to the hands of the frog on the first strip, so that he and the buttons stay in sight.
    private var roomForTowns: FootRoom {
        FootRoom(
            page: size.height, own: own + fieldHeight + 6, edge: safeTop + max(126, headHeight + 32), limit: limit)
    }

    /// So that the first place can still be opened.
    private var roomForSentence: CGFloat {
        let edge = safeTop + headHeight + (hasFrog ? 80 + PlacesPlan.frogRise : 60)
        return FootRoom(
            page: size.height, own: own + 12 + fieldHeight + 6 + waysHeight, edge: edge, limit: edge
        ).height
    }

    /// Of what stands beside the field. Two more lines each would leave nothing of the list.
    fileprivate static let largestSize = DynamicTypeSize.accessibility2

    // MARK: Other ways to a place

    private var way: LocationWay {
        LocationWay(isLocating: services.location.isLocating, problem: services.location.problem, hasHere: hasHere)
    }

    private var ways: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                if way.button != nil {
                    locationWay
                    Spacer(minLength: 0)
                }
                mapAndRoad
            }
            VStack(alignment: .leading, spacing: 0) {
                locationWay
                HStack(spacing: 12) { mapAndRoad }
            }
            VStack(alignment: .leading, spacing: 0) {
                locationWay
                MapWayButton(action: showMap)
                roadWay
            }
        }
        .buttonStyle(WayButtonStyle(palette: look.palette))
        .dynamicTypeSize(...Self.largestSize)
    }

    @ViewBuilder private var mapAndRoad: some View {
        MapWayButton(action: showMap)
        Spacer(minLength: 0)
        roadWay
    }

    private var roadWay: some View { RoadWayButton { window.isShowingRoad = true } }

    private var locationWay: some View {
        LocationWayButton(way: way) {
            isAskingHere = true
            services.location.ask()
        }
    }

    private func showMap() {
        isTyping = false
        window.isShowingMap = true
    }

    /// Without a place there is no strip for him to hold.
    private var frog: some View {
        let height = SheetMotion.frogWidth * Stage.frogPicture.height / Stage.frogPicture.width
        return LivingFrog(
            mood: look.mood, isResting: window.isFinding || window.isShowingRoad,
            size: CGSize(width: SheetMotion.frogWidth, height: height), sounds: services.sounds)
            .pageFrog(window)
            .padding(.trailing, 12)
            .offset(y: -height * Stage.frogChin / Stage.frogPicture.height)
    }
}

/// What can be done about the current location, or nothing once that is in the list.
struct LocationWayButton: View {
    let way: LocationWay
    let ask: () -> Void

    var body: some View {
        switch way.button {
        case .use: Button("Use my location", systemImage: "location.fill", action: ask)
        case .looking:
            Button {} label: {
                Label { Text("Use my location") } icon: { ProgressView().controlSize(.small) }
            }
            .accessibilityLabel("Looking for where you are…")
            .disabled(true)
        case .settings: LocationSettingsButton()
        case nil: EmptyView()
        }
    }
}

struct MapWayButton: View {
    let action: () -> Void

    var body: some View { Button("Choose on a map", systemImage: "map.fill", action: action) }
}

/// Opens the page "Weather on the road".
struct RoadWayButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text("On the road", comment: "A button under the list of places that opens the weather on a drive.")
            } icon: {
                // Wider than the other symbols, whose words it has to stand in line with.
                Image(systemName: "road.lanes").padding(.horizontal, -2)
            }
        }
    }
}

private struct LocationSettingsButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Open Settings", systemImage: "arrow.up.right") {
            #if os(iOS)
            let address = UIApplication.openSettingsURLString
            #else
            let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
            #endif
            if let url = URL(string: address) { openURL(url) }
        }
    }
}

/// 44 high, with a blue symbol before 17 pt words, or 19 pt in line with others.
struct WayButtonStyle: ButtonStyle {
    let palette: Palette
    /// Room for the symbol, where the words stand in line with others.
    var symbolWidth: CGFloat?
    /// Where the page sets its own.
    var font: Font?

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(WayLabelStyle(palette: palette, symbolWidth: symbolWidth, font: font))
            .foregroundStyle(Color(isEnabled ? palette.ink : palette.ink2))
            .frame(minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

private struct WayLabelStyle: LabelStyle {
    let palette: Palette
    let symbolWidth: CGFloat?
    let font: Font?

    @ScaledMetric(relativeTo: .title3) private var size = 19

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon.imageScale(.small).foregroundStyle(Color(palette.blue)).frame(minWidth: symbolWidth)
            configuration.title.tracking(-0.25).multilineTextAlignment(.leading)
        }
        .font(font ?? (symbolWidth == nil ? .body.weight(.medium) : .system(size: size, weight: .medium)))
    }
}

/// A new name for a pin of one's own. An empty one gives it back the name of its town.
struct RenameForm: View {
    let pin: Place
    let places: PlacesModel
    let palette: Palette
    let titleFont: Font
    /// Not where the room is only enough for the field and the buttons.
    let hasTitle: Bool
    /// A sheet lies over it.
    let isCovered: Bool
    let remember: (String) -> Void
    let close: () -> Void

    @State private var name: String
    @ScaledMetric(relativeTo: .title3) private var size = 19
    @FocusState private var isTyping: Bool

    init(
        pin: Place, places: PlacesModel, palette: Palette, titleFont: Font = .headline, hasTitle: Bool = true,
        typed: String? = nil, isCovered: Bool = false, remember: @escaping (String) -> Void = { _ in },
        close: @escaping () -> Void
    ) {
        self.pin = pin
        self.places = places
        self.palette = palette
        self.titleFont = titleFont
        self.hasTitle = hasTitle
        self.isCovered = isCovered
        self.remember = remember
        self.close = close
        let own: String? = if case .pin(_, let own, _) = pin.kind { own } else { nil }
        _name = State(initialValue: typed ?? own ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if hasTitle {
                Text("Name of the place")
                    .font(titleFont)
                    .foregroundStyle(Color(palette.ink2))
                    .accessibilityAddTraits(.isHeader)
            }
            SheetField(prompt: Text(verbatim: pin.unnamedPinName()), text: $name, palette: palette)
                .focused($isTyping)
                .submitLabel(.done)
                .onSubmit(rename)
                .accessibilityLabel("Name of the place")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(spacing: 10) { buttons }
            }
            .font(.system(size: size, weight: .semibold))
            .buttonStyle(WideButtonStyle(palette: palette))
        }
        .onChange(of: name) { remember(name) }
        .task {
            await ScreenTurn.end()
            if !isCovered { isTyping = true }
        }
    }

    @ViewBuilder private var buttons: some View {
        Group {
            Button("Cancel", action: close)
                // What lies over it has a button of its own for the key.
                .keyboardShortcut(isCovered ? nil : .cancelAction)
            Button("Rename", action: rename)
        }
        // One word each, which would break anywhere.
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func rename() {
        if case .pin(let id, _, _) = pin.kind { places.rename(pin: id, to: name) }
        close()
    }
}

/// The towns over the field, or why there are none.
private struct TownAnswers: View {
    let answer: TownAnswer
    let pinned: Set<Place.ID>
    let palette: Palette
    let room: FootRoom
    let choose: (Place) -> Void
    let pin: (Place) -> Void
    let showMap: () -> Void

    @State private var bestHeight: CGFloat = 0
    @State private var mapHeight: CGFloat = 44
    /// Where the words of the field begin.
    fileprivate static let indent: CGFloat = 49

    var body: some View {
        Group {
            switch answer {
            case .found(let hits): list(hits)
            case .nothing, .unread: if let sentence = answer.sentence { empty(Text(sentence)) }
            }
        }
        .padding(.bottom, 6)
    }

    private func list(_ hits: [TownHit]) -> some View {
        FootScroll(room: room.height, last: bestHeight) {
            VStack(spacing: 0) {
                ForEach(Array(hits.enumerated().reversed()), id: \.element.id) { index, hit in
                    TownHitRow(
                        hit: hit, isPinned: pinned.contains(hit.id), palette: palette, choose: choose, pin: pin)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                            if hit.id == hits.first?.id { bestHeight = height }
                        }
                        .accessibilitySortPriority(Double(hits.count - index))
                }
            }
            .accessibilityElement(children: .contain)
        }
        // Begun anew for other towns. A list that only changed would stay at the end of a large best one.
        .id(hits.map(\.id))
    }

    private func empty(_ sentence: Text) -> some View {
        // The button stays in sight under the sentence.
        var room = room
        room.own += 12 + mapHeight
        return VStack(alignment: .leading, spacing: 4) {
            FootScroll(room: room.height, last: .infinity) {
                sentence
                    .tracking(-0.25)
                    .foregroundStyle(Color(palette.ink2))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, Self.indent)
            .padding(.trailing, 8)
            MapWayButton(action: showMap)
                .buttonStyle(WayButtonStyle(palette: palette, symbolWidth: 21))
                .padding(.leading, 18)
                .dynamicTypeSize(...PlacesFoot.largestSize)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { mapHeight = $0 }
        }
        .padding(.top, 8)
    }
}

/// A town that was found, and the button that pins it.
struct TownHitRow: View {
    let hit: TownHit
    let isPinned: Bool
    let palette: Palette
    /// In the narrow column of a wide window, where Return opens the marked one.
    var isColumn = false
    /// The region is cut rather than taking a second line.
    var isTight = false
    var isMarked = false
    let choose: (Place) -> Void
    let pin: (Place) -> Void

    @ScaledMetric(relativeTo: .title3) private var nameSize = 19

    var body: some View {
        HStack(spacing: 0) {
            Button { choose(hit.place) } label: {
                VStack(alignment: .leading, spacing: 0) {
                    if isColumn {
                        Text(verbatim: hit.name).wideText(.body, weight: .semibold)
                        Text(verbatim: hit.area).wideText(.subheadline).foregroundStyle(Color(palette.ink2))
                            .lineLimit(isTight ? 1 : nil)
                    } else {
                        Text(verbatim: hit.name).font(.system(size: nameSize, weight: .medium))
                        Text(verbatim: hit.area).font(.subheadline).foregroundStyle(Color(palette.ink2))
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, isColumn ? 7 : 6)
                .padding(.leading, isColumn ? 14 : TownAnswers.indent)
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(.rect)
            }
            Button { pin(hit.place) } label: {
                PinLabel(isPinned: isPinned)
                    .labelStyle(.iconOnly)
                    .font(.system(size: isColumn ? 17 : 18, weight: .medium))
                    .foregroundStyle(Color(isPinned ? palette.ink2 : palette.blue))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .disabled(isPinned)
            .padding(.trailing, isColumn ? 6 : 0)
        }
        .buttonStyle(FadingButtonStyle())
        .background {
            if isMarked { Color.clear.modifier(Well(corner: 28, palette: palette)) }
        }
        // One element for each town: choosing it, with pinning among its actions.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(hit.name), \(hit.area)"))
        .accessibilityValue(isPinned ? PinLabel.title(isPinned: true) : Text(verbatim: ""))
        .accessibilityAddTraits(isMarked ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose(hit.place) }
        .accessibilityActions {
            if !isPinned { Button { pin(hit.place) } label: { PinLabel.title(isPinned: false) } }
        }
    }
}

/// The phone while it is turned, or a sheet of the system on its way. A keyboard that is called up then stays in the
/// measures of the page.
@MainActor
private enum ScreenTurn {
    static func end() async {
        #if os(iOS)
        while isUnderWay, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(16)) }
        #endif
    }

    #if os(iOS)
    private static var isUnderWay: Bool {
        UIApplication.shared.connectedScenes.contains { scene in
            (scene as? UIWindowScene)?.windows.contains { $0.rootViewController?.transitionCoordinator != nil } == true
        }
    }
    #endif
}

/// Words on the low sheet, as high as they are up to their room. Then they scroll, soft where they go on.
private struct FootScroll<Content: View>: View {
    let room: CGFloat
    /// How high the part at the end is that is read first: 0 for the end itself, infinite for all of it.
    let last: CGFloat
    @ViewBuilder let content: Content

    @State private var height: CGFloat = 0
    @State private var position = ScrollPosition()

    var body: some View {
        let offset = FootRoom.offset(of: height, last: last, in: room)
        UpTo(room: room) {
            ScrollView {
                content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            }
            .scrollPosition($position)
            .defaultScrollAnchor(last == .infinity ? .top : .bottom)
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            // So that the keyboard does not leave large text a single row.
            .scrollDismissesKeyboard(.immediately)
        }
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: offset > 0 ? 14 : 0)
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: height - offset > room + 1 ? 14 : 0)
            }
        }
        .onChange(of: [height, last]) { position.scrollTo(y: offset) }
        // The keyboard comes. When it goes, a finger has scrolled.
        .onChange(of: room) { old, new in if new < old { position.scrollTo(y: offset) } }
    }
}

/// Its one view at its own height, but not higher than `room`.
private struct UpTo: Layout {
    let room: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let own = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? own.width, height: min(own.height, max(0, room)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
