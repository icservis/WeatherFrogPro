import CoreGraphics
import Foundation
import WeatherFrogKit

/// What the list of places shows, from top to bottom: strips of sky, and sheets with a heading between them.
struct PlacesPlan: Equatable {
    enum Heading: Hashable {
        case here, pinned, recent

        var name: LocalizedStringResource {
            switch self {
            case .here: "My location"
            case .pinned: "Pinned"
            case .recent: "Recent"
            }
        }
    }

    enum Item: Equatable, Identifiable {
        case strip(PlaceStripPlan)
        /// - Parameter isUnderFrog: the strip after it is the open one, whose frog needs room. In a wide window none
        ///   sits there, but the sheet over the open strip ends in other corners.
        case heading(Heading, isUnderFrog: Bool)

        enum ID: Hashable {
            case strip(Place.ID), heading(Heading)
        }

        var id: ID {
            switch self {
            case .strip(let strip): .strip(strip.id)
            case .heading(let heading, _): .heading(heading)
            }
        }
    }

    let items: [Item]
    /// Stands on the page itself, over the first strip.
    let topHeading: Heading?
    /// The first strip is the open one, with the frog on its edge.
    let isFrogFirst: Bool
    let canEdit: Bool
    /// Without any place there is no strip for the frog, so he holds the low sheet. While "My location" is the open one
    /// and nobody knows where that is he waits on its page: here he would sit before the numbers of the last strip.
    let isFrogBelow: Bool

    /// How far a sheet reaches under the next one.
    static let lap: CGFloat = 40
    /// What a strip is higher when the frog sits on the next one, so that he is not in front of its words.
    static let frogRoom: CGFloat = 38
    /// How far he reaches over the edge that he holds.
    static let frogRise: CGFloat = SheetMotion.frogWidth * Stage.frogChin / Stage.frogPicture.width
    /// From the right margin of the title to his left eye, with some air.
    static let frogSide: CGFloat = SheetMotion.frogWidth * 0.77 + 4
    /// Up from the edge of a strip to the foot of its number.
    static let figureFoot: CGFloat = 19
    static let figureHeight: CGFloat = 44

    /// What can be seen of a strip with two lines, and of a sheet with a heading.
    var stripHeight: CGFloat { isFrogFirst ? 88 : 82 }
    var headingHeight: CGFloat { isFrogFirst ? 50 : 46 }

    /// The first edge, from the safe area down. The frog must not touch the buttons over him.
    var top: CGFloat {
        if isFrogFirst { return canEdit ? 94 : 88 }
        if case .strip(let first) = items.first, first.isHere { return 62 }
        return 84
    }

    /// How far the list is scrolled at first, so that an open place far down in it, and its frog, can be seen.
    /// - Parameter strip: where it lies on the list, as far as it can be seen.
    static func firstOffset(of strip: (top: CGFloat, height: CGFloat), page: CGFloat, foot: CGFloat) -> CGFloat {
        // Its name and a line are enough where the words are large.
        if strip.top + min(strip.height, 110) < page - foot { return 0 }
        return max(0, strip.top - min(page / 3, (page - foot) * 0.6))
    }

    /// - Parameters:
    ///   - isFrogFirst: given while a place is dragged, so that the heights stay as they are.
    ///   - isAsking: the weather of the list is asked for.
    ///   - isColumn: the list of a wide window, over whose first strip there is always the title of its group.
    init(
        book: PlaceBook, statuses: [Place.ID: PlaceListWeather.Status], openID: Place.ID?, isEditing: Bool = false,
        isFrogFirst: Bool? = nil, isAsking: Bool = true, isColumn: Bool = false
    ) {
        let recent = book.recent.map(\.place)
        // Without the current location, which is told apart by its own strip.
        let shared = PlaceText.sharedNames(book.pinned + recent)
        func strip(_ place: Place, isPinned: Bool = false) -> PlaceStripPlan {
            PlaceStripPlan(
                place: place, isPinned: isPinned, isOpen: place.id == openID,
                needsArea: shared.contains(PlaceText.name(place)), status: statuses[place.id] ?? .onItsWay,
                isAsking: isAsking)
        }
        var items: [Item] = []
        if let here = book.here { items.append(.strip(strip(here.place))) }
        if !items.isEmpty, !book.pinned.isEmpty { items.append(.heading(.pinned, isUnderFrog: false)) }
        let first: Heading? = !items.isEmpty ? .here : !book.pinned.isEmpty ? .pinned : recent.isEmpty ? nil : .recent
        topHeading = isColumn || first == .pinned ? first : nil
        items += book.pinned.map { .strip(strip($0, isPinned: true)) }
        if !recent.isEmpty, topHeading != .recent { items.append(.heading(.recent, isUnderFrog: false)) }
        items += recent.map { .strip(strip($0)) }

        for index in items.indices.dropLast() {
            guard case .strip(let next) = items[index + 1], next.isOpen else { continue }
            switch items[index] {
            case .strip(var strip):
                strip.isUnderFrog = true
                items[index] = .strip(strip)
            case .heading(let heading, _):
                items[index] = .heading(heading, isUnderFrog: true)
            }
        }
        let isOpenFirst = if case .strip(let first) = items.first { first.isOpen } else { false }
        self.isFrogFirst = isFrogFirst ?? isOpenFirst
        canEdit = book.pinned.count > 1 || isEditing
        isFrogBelow = items.isEmpty
        self.items = items
    }

    var strips: [PlaceStripPlan] {
        items.compactMap { if case .strip(let strip) = $0 { strip } else { nil } }
    }

    var hasWeather: Bool { strips.contains { $0.row != nil } }
}

/// One place in the list.
struct PlaceStripPlan: Equatable, Identifiable {
    let id: Place.ID
    let place: Place
    let isPinned: Bool
    let isOpen: Bool
    let name: String
    /// Where the place is, when another one has the same name.
    let area: String?
    let status: PlaceListWeather.Status
    let isAsking: Bool
    /// The next strip is the open one, whose frog needs room.
    var isUnderFrog = false

    init(place: Place, isPinned: Bool, isOpen: Bool, needsArea: Bool, status: PlaceListWeather.Status, isAsking: Bool) {
        id = place.id
        self.place = place
        self.isPinned = isPinned
        self.isOpen = isOpen
        self.status = status
        self.isAsking = isAsking
        if case .here = place.kind {
            name = String(localized: "My location")
            area = nil
        } else {
            name = PlaceText.name(place)
            area = needsArea ? PlaceText.area(of: place) ?? place.coordinate.text() : nil
        }
    }

    var isHere: Bool { id == Place.hereID }

    var scenery: Scenery? {
        row.map { Scenery(condition: $0.condition, temperature: $0.temperature, isDaylight: $0.isDaylight) }
    }

    var row: PlaceListWeather.Row? {
        if case .known(let row) = status { row } else { nil }
    }

    /// The weather in words, or why there is none, for the current location after the town it is in.
    var line: String {
        // Without a town nearby its name says "My location" once more.
        guard case .here(let near?) = place.kind else { return weather }
        let town = near.name(in: Locale.current.language)
        return weather.isEmpty ? town : "\(town) · \(weather)"
    }

    private var weather: String {
        switch status {
        case .known(let row): return String(localized: row.condition.name)
        // Nothing is loaded for a list that is only seen behind a search.
        case .onItsWay: return isAsking ? String(localized: "Loading the weather…") : ""
        case .failed(.offline):
            return String(localized: "The weather service can't be reached. Check your internet connection.")
        case .failed(.notPermitted):
            return String(localized: "WeatherKit refused this app. It may not be switched on for it.")
        case .failed(.cancelled), .failed(.unavailable):
            return String(localized: "The weather is unavailable right now.")
        }
    }

    /// In the order in which they stand. The current location has none.
    var actions: [PlaceAction] {
        switch place.kind {
        case .here: []
        // Only pins have names of their own.
        case .pin: [.rename, isPinned ? .unpin : .pin, .remove]
        case .town: [isPinned ? .unpin : .pin, .remove]
        }
    }
}

enum PlaceAction: Hashable {
    case rename, pin, unpin, remove

    var name: LocalizedStringResource {
        switch self {
        case .rename: "Rename"
        case .pin: "Pin"
        case .unpin: "Unpin"
        case .remove: "Remove"
        }
    }

    var symbol: String {
        switch self {
        case .rename: "pencil"
        case .pin: "pin.fill"
        case .unpin: "pin.slash.fill"
        case .remove: "trash.fill"
        }
    }
}

/// The pinned places while one of them is dragged.
struct PlaceOrder: Equatable {
    private(set) var ids: [Place.ID]
    /// How much of each can be seen, without the room for the frog.
    let heights: [Place.ID: CGFloat]
    /// The strip with the frog, before which there is room for him.
    let openID: Place.ID?
    /// None in a wide window.
    var frogRoom = PlacesPlan.frogRoom

    /// The edge of a place, from that of the first one.
    func top(of id: Place.ID) -> CGFloat {
        let before = ids.prefix { $0 != id }
        let hasRoom = before.dropFirst().contains { $0 == openID } || (id == openID && !before.isEmpty)
        return before.reduce(hasRoom ? frogRoom : 0) { $0 + (heights[$1] ?? 0) }
    }

    /// Puts a place where its edge is nearest to `top`.
    mutating func move(_ id: Place.ID, to top: CGFloat) {
        guard ids.contains(id) else { return }
        let others = ids.filter { $0 != id }
        var edge: CGFloat = 0
        var best = (index: 0, distance: abs(top))
        for (index, other) in others.enumerated() {
            edge += heights[other] ?? 0
            if abs(edge - top) < best.distance { best = (index + 1, abs(edge - top)) }
        }
        ids = others
        ids.insert(id, at: best.index)
    }

    /// The same order as a move in the list `old`, or `nil` when nothing moved.
    func change(of id: Place.ID, in old: [Place.ID]) -> (from: Int, to: Int)? {
        guard let from = old.firstIndex(of: id), let to = ids.firstIndex(of: id), from != to else { return nil }
        // The destination counts the places before the move.
        return (from, to > from ? to + 1 : to)
    }
}
