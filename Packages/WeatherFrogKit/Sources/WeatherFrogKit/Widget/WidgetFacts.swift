/// What widgets show apart from the weather. As long as it stays the same there is nothing to tell them.
public struct WidgetFacts: Sendable, Hashable, Codable {
    /// Shown by a widget without a choice.
    private let first: Place?
    private let pinned: [Place]
    /// In no particular order: looking at a recent place again changes no widget, unless it comes first.
    private let others: [Place]
    private let units: UnitChoices

    public init(_ book: PlaceBook, units: UnitChoices) {
        first = book.widgetPlace(nil)
        pinned = book.pinned
        others = (book.recent.map(\.place) + [book.here?.place].compactMap(\.self)).sorted { $0.id < $1.id }
        self.units = units
    }
}
