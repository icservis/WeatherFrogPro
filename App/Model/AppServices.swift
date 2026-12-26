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
    /// A place asked for by a launch argument. It wins over what a window remembers, which may arrive
    /// after the window has appeared, until a person picks a place.
    var launchPlaceID: Place.ID?
    #if os(macOS)
    /// The weather of the windows, for the settings window beside them.
    var windows = WindowOrder<WeatherModel>()
    #endif

    @ObservationIgnored private let provider: ForecastProvider

    init(provider: ForecastProvider, places: PlacesModel, credit: CreditModel.Credit) {
        self.provider = provider
        self.places = places
        self.credit = CreditModel(provider: provider, credit: credit)
        listWeather = PlaceListWeather(provider: provider, places: places, credit: self.credit)
        towns = try? TownList()
        location = LocationModel(places: places, towns: towns)
        alerts = .standard(provider: provider, places: places)
        listWeather.onForecast = { [alerts] in alerts.receive($0, for: $1) }
    }

    func makeWeatherModel() -> WeatherModel {
        WeatherModel(provider: provider, credit: credit)
    }
}
