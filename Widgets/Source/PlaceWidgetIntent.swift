import AppIntents
import WeatherFrogKit
import WidgetKit

/// The one choice of the widget.
struct PlaceWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Weather of a place"
    static let description = IntentDescription("Shows the weather of one of your places.")

    /// Empty until a person has chosen. The widget then shows the first place of the list.
    @Parameter(title: "Place") var place: PlaceChoice?
}

/// A place as the system lists and stores it. The id is that of the place book and must never change.
struct PlaceChoice: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Place"
    static let defaultQuery = PlaceChoiceQuery()

    let id: Place.ID
    let name: String
    let area: String?

    var displayRepresentation: DisplayRepresentation {
        // Names are data, not texts to be translated.
        area.map { DisplayRepresentation(title: "\(name)", subtitle: "\($0)") }
            ?? DisplayRepresentation(title: "\(name)")
    }

    init(_ place: Place) {
        id = place.id
        if place.id == Place.hereID {
            name = String(localized: "My location")
            // The town, which is the name of the place everywhere else.
            area = PlaceText.name(place) == name ? nil : PlaceText.name(place)
        } else {
            name = PlaceText.name(place)
            area = PlaceText.area(of: place)
        }
    }

    /// A place that is no longer in the book.
    init(deleted id: Place.ID) {
        self.id = id
        name = String(localized: "No place", comment: "In the settings of a widget whose place was deleted.")
        area = nil
    }

    /// A place of which nothing is known, because the book could not be read. It may well be there.
    init(unread id: Place.ID) {
        self.id = id
        name = String(localized: "Place")
        area = nil
    }
}

struct PlaceChoiceQuery: EntityQuery {
    func entities(for identifiers: [Place.ID]) async throws -> [PlaceChoice] {
        let book = WidgetServices.book()
        // A deleted place has to be answered for as well. Left out, the system would empty the choice, and the
        // widget would show the first place of the list instead.
        return identifiers.map { id in
            switch WidgetPlace(id, in: book) {
            case .found(let place): PlaceChoice(place)
            case .none, .removed: PlaceChoice(deleted: id)
            case .unread: PlaceChoice(unread: id)
            }
        }
    }

    func suggestedEntities() async throws -> [PlaceChoice] {
        (WidgetServices.book()?.widgetChoices ?? []).map(PlaceChoice.init)
    }

    func defaultResult() async -> PlaceChoice? {
        WidgetServices.book()?.widgetChoices.first.map(PlaceChoice.init)
    }
}
