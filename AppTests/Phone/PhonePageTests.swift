import Testing

struct PhonePageTests {
    private func page(
        _ page: WindowState.Page = .today, isFinding: Bool = false, hasPlaces: Bool = true,
        isSearchingHere: Bool = false, hasWeather: Bool = true
    ) -> PhonePage {
        PhonePage(
            window: page, isFinding: isFinding, hasPlaces: hasPlaces, isSearchingHere: isSearchingHere,
            hasWeather: hasWeather)
    }

    @Test func theWeatherDecidesBetweenTodayAndThePageWithout() {
        #expect(page() == .today)
        #expect(page(hasWeather: false) == .noWeather)
        // The chart lies over Today, and waits while there is nothing to draw.
        #expect(page(.chart) == .today)
        #expect(page(.chart, hasWeather: false) == .noWeather)
    }

    /// The chart goes with the weather, though the window comes back to it.
    @MainActor @Test func aChartCoversNoPageWithoutWeather() {
        let window = WindowState()
        #expect(!window.isCovered && !window.isSceneCovered)
        window.page = .chart
        #expect(window.isCovered && !window.isSceneCovered)
        window.isShowingSettings = true
        #expect(window.isSceneCovered)
        window.isShowingSettings = false
        window.page = .places
        #expect(window.isCovered && window.isSceneCovered)
    }

    @Test func aWindowWithoutAPlaceStartsAnew() {
        #expect(page(hasPlaces: false, hasWeather: false) == .start)
        #expect(page(isSearchingHere: true, hasWeather: false) == .start)
        // Also after the last place was removed from the list.
        #expect(page(.places, hasPlaces: false, hasWeather: false) == .start)
    }

    @Test func thePlacesAreThereForTheSearchToo() {
        #expect(page(.places) == .places)
        #expect(page(.places, isSearchingHere: true, hasWeather: false) == .places)
        #expect(page(isFinding: true) == .places)
        #expect(page(isFinding: true, hasPlaces: false, hasWeather: false) == .places)
    }

    @Test func theWayBackEndsAtTheSettings() {
        for step in SettingsStep.allCases {
            var step = step, steps = 0
            while let back = step.back { (step, steps) = (back, steps + 1) }
            #expect(step == .settings && steps <= 2)
        }
    }

    /// Whichever way they were closed: a phone that is turned shows them on another sheet.
    @MainActor @Test func theSettingsOpenAtTheirStart() {
        let window = WindowState()
        window.isShowingSettings = true
        window.settingsStep = .licence
        // The page is still on the sheet while that goes down.
        window.isShowingSettings = false
        #expect(window.settingsStep == .licence)
        window.isShowingSettings = true
        #expect(window.settingsStep == .settings)
        window.settingsStep = .about
        window.isShowingSettings = true
        #expect(window.settingsStep == .about)
    }
}
