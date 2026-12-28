import Observation
import WeatherFrogKit

/// The objects that all windows share. Made once, by the app.
@MainActor @Observable
final class AppServices {
    let places: PlacesModel
    let credit: CreditModel
    let listWeather: PlaceListWeather
    let towns: TownList?
    let location: LocationModel
    let alerts: AlertsModel
    let sounds = FrogSounds()
    let links = LinkPost()
    /// `nil` in a build that shares nothing with its widgets, or has none.
    let widgets: WidgetTeller?
    /// A place asked for by a launch argument. It wins over what a window remembers, which may arrive
    /// after the window has appeared, until a person picks a place.
    var launchPlaceID: Place.ID?
    /// The weather of the windows, for the settings window beside them on a Mac, and to know which is in front.
    var windows = WindowOrder<WeatherModel>()

    @ObservationIgnored private let provider: ForecastProvider

    init(provider: ForecastProvider, places: PlacesModel, credit: CreditModel.Credit, widgets: WidgetTeller? = nil) {
        self.provider = provider
        self.places = places
        self.widgets = widgets
        self.credit = CreditModel(provider: provider, credit: credit)
        listWeather = PlaceListWeather(provider: provider, places: places, credit: self.credit)
        towns = try? TownList()
        location = LocationModel(places: places, towns: towns)
        alerts = .standard(provider: provider, places: places, links: links)
        places.onStored = { [widgets, alerts] in
            widgets?.hear($0)
            // The place that alerts are for may be another one now.
            Task { await alerts.check() }
        }
        listWeather.onForecast = { [alerts] in alerts.receive($0, for: $1) }
    }

    func makeWeatherModel() -> WeatherModel {
        WeatherModel(provider: provider, credit: credit)
    }
}
