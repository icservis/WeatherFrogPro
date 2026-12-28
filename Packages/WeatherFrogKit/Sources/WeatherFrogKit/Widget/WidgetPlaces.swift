import Foundation

extension PlaceBook {
    /// The places a widget offers: where the person is, then the pinned ones, then the recent ones.
    public var widgetChoices: [Place] {
        [here?.place].compactMap(\.self) + pinned + recent.map(\.place)
    }

    /// The place of a widget: the first one until a person has chosen. `nil` when the chosen one is gone,
    /// because the weather of another town must not stand in for it.
    public func widgetPlace(_ id: Place.ID?) -> Place? {
        id.map(place(withID:)) ?? widgetChoices.first
    }
}

/// Whose weather a widget shows.
public enum WidgetPlace: Sendable, Hashable {
    case found(Place)
    /// There is no place at all.
    case none
    /// The chosen one was deleted, and there are others to choose from.
    case removed
    /// There is a place book, but it could not be read. That says nothing about the places in it.
    case unread

    /// - Parameter book: `nil` for one that cannot be read, as from `PlaceStore.peek`.
    public init(_ id: Place.ID?, in book: PlaceBook?) {
        self = book.map {
            $0.widgetPlace(id).map(Self.found) ?? ($0.widgetChoices.isEmpty ? .none : .removed)
        } ?? .unread
    }
}

/// What a tap on a widget opens.
public struct PlaceLink: Sendable, Hashable {
    public enum Page: String, Sendable, Hashable, CaseIterable {
        case today, warnings
    }

    public static let scheme = "weatherfrog"

    public let place: Place.ID
    public let page: Page

    public init(place: Place.ID, page: Page = .today) {
        self.place = place
        self.page = page
    }

    /// `nil` for anything that is not exactly such a link.
    public init?(_ url: URL) {
        let parts = url.pathComponents
        guard let page = url.host().flatMap(Page.init), parts.count == 2 else { return nil }
        self.init(place: parts[1], page: page)
        guard self.url?.absoluteString == url.absoluteString else { return nil }
    }

    /// Such as `weatherfrog://today/town-3067696`.
    public var url: URL? {
        var parts = URLComponents()
        parts.scheme = Self.scheme
        parts.host = page.rawValue
        parts.path = "/" + place
        return parts.url
    }

    /// The place itself, or `nil` when it is not in the book. The app then opens as usual.
    public func place(in book: PlaceBook) -> Place? { book.place(withID: place) }
}
