import Foundation
import WeatherFrogKit

/// Tells the widgets when something they show has changed. The system grants them only so many reloads, so nothing
/// is said without news, and what happens within a moment is said once.
@MainActor
final class WidgetTeller {
    private static let toldKey = "toldWidgets"

    private let units: () -> UnitChoices
    private let defaults: UserDefaults
    private let delay: Duration
    private let reload: () -> Void

    /// As it is in the file, where the widgets read it. `nil` until the file was read.
    private var book: PlaceBook?
    private var hasNewForecast = false
    private var timer: Task<Void, Never>?

    /// - Parameter defaults: keeps what was told last, so that a launch without news is no reason to reload.
    init(
        units: @escaping () -> UnitChoices, defaults: UserDefaults = .standard, delay: Duration = .seconds(2),
        reload: @escaping () -> Void
    ) {
        self.units = units
        self.defaults = defaults
        self.delay = delay
        self.reload = reload
    }

    func hear(_ stored: PlaceBook) {
        book = stored
        tellSoon()
    }

    func hearUnits() {
        tellSoon()
    }

    /// Of a forecast that came from the weather service, not of one that the widgets may have stored themselves.
    func hearForecast(at place: Coordinate) {
        if let book, !book.widgetChoices.contains(where: { $0.coordinate == place }) { return }
        hasNewForecast = true
        tellSoon()
    }

    private func tellSoon() {
        guard timer == nil else { return }
        timer = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            tellNow()
        }
    }

    /// For when the app may be stopped any moment.
    func tellNow() {
        timer?.cancel()
        timer = nil
        guard let book else { return }
        let facts = WidgetFacts(book, units: units())
        let told = defaults.data(forKey: Self.toldKey).flatMap { try? JSONDecoder().decode(WidgetFacts.self, from: $0) }
        guard hasNewForecast || facts != told else { return }
        hasNewForecast = false
        defaults.set(try? JSONEncoder().encode(facts), forKey: Self.toldKey)
        reload()
    }
}
