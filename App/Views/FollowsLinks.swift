import SwiftUI
import WeatherFrogKit

/// Opens the place that a widget or an alert was tapped for. An address may come from any app on the device: it only
/// chooses among the places of the book, and any other is as if it had not come.
struct FollowsLinks: ViewModifier {
    let services: AppServices
    let weather: WeatherModel
    let window: WindowState
    /// The place asked for, already before the places are read, so that no other one is shown first.
    @Binding var linkedID: Place.ID?
    let open: (Place) -> Void

    /// One that waits for the places.
    @State private var link: PlaceLink?
    @State private var wish: WarningsWish?
    #if os(iOS)
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appearsActive) private var appearsActive
    #endif

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            // The system has chosen the window, and brings it to the front.
            .onOpenURL { if let link = PlaceLink($0) { receive(link) } }
            .onChange(of: isInSight && appearsActive, initial: true) { _, isActive in
                services.windows.show(weather, isActive: isActive)
            }
            .onDisappear { services.windows.close(weather) }
            #else
            // An open window takes the address, or a new one would come for each.
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
            .onOpenURL { if let link = PlaceLink($0) { services.links.receive(link) } }
            #endif
            .onChange(of: isAddressed, initial: true) {
                if isAddressed, let link = services.links.take() { receive(link) }
            }
            .onChange(of: services.places.isLoaded) { follow() }
            .task(id: step) { await go(step) }
    }

    #if os(iOS)
    private var isInSight: Bool { scenePhase == .active }
    #else
    private let isInSight = true
    #endif

    private var isAddressed: Bool {
        services.links.link != nil && services.windows.front === weather && isInSight
    }

    private func receive(_ new: PlaceLink) {
        link = new
        if !services.places.isLoaded { linkedID = new.place }
        follow()
    }

    private func follow() {
        guard services.places.isLoaded, let link else { return }
        self.link = nil
        guard let place = link.place(in: services.places.book) else {
            if linkedID == link.place { linkedID = nil }
            return
        }
        let keepsWarnings = link.page == .warnings && place.id == weather.place?.id
        window.closeAll(keepsWarnings: keepsWarnings)
        open(place)
        linkedID = place.id
        wish = link.page == .warnings && !window.isShowingWarnings ? WarningsWish(place: place.id) : nil
    }

    // MARK: The warnings

    private var step: WarningsWish.Step? {
        var hasWarnings: Bool?
        if case .forecast(let forecast) = weather.state {
            hasWarnings = forecast.warnings?.value.warnings.isEmpty == false
        }
        return wish?.step(
            shown: weather.place?.id, hasPage: window.layout == .phone || window.layout == .chart,
            hasWarnings: hasWarnings, isMoving: window.isTurning || window.isFrogOnSheet, isCovered: window.isCovered)
    }

    private func go(_ step: WarningsWish.Step?) async {
        switch step {
        case nil, .waits: break
        case .asks(let place):
            await weather.refresh()
            // Another link may have come since.
            if wish?.place == place { wish?.hasAsked = true }
        case .opens:
            // What was open begins to go only with the next picture, and then this is called off.
            guard (try? await Task.sleep(for: .milliseconds(100))) != nil else { return }
            // The page of another place may still be on its way to where it stands. The sheet is measured by its edge.
            while !window.arriving.isEmpty {
                guard (try? await Task.sleep(for: .milliseconds(50))) != nil else { return }
            }
            wish = nil
            window.isShowingWarnings = true
        case .ends: wish = nil
        }
    }
}
