import Foundation
import WeatherFrogKit

/// What a tap on an alert opens. Nothing else is ever opened.
enum AlertLink: Sendable, Hashable {
    /// The page of an official warning, which Apple asks for.
    case agency(URL)
    case place(PlaceLink)

    init?(_ url: URL) {
        if url.scheme == "https" {
            self = .agency(url)
        } else if let link = PlaceLink(url) {
            self = .place(link)
        } else {
            return nil
        }
    }
}

extension WeatherAlert {
    /// The agency's page, or else the place in the app.
    func tapLink(at place: Place.ID) -> URL? {
        if let link, case .agency = AlertLink(link) { return link }
        return PlaceLink(place: place, page: warning == nil ? .today : .warnings).url
    }
}
