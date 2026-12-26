import Testing
import WeatherFrogKit

@MainActor @Suite struct WindowStateTests {
    @Test func theListStandsBesideThePageOnlyInALargeWindow() {
        let window = WindowState()
        window.arrange(.places)
        #expect(window.hasPlacesOpen && window.showsPlaces && window.page == .today)
        window.togglePlaces()
        #expect(!window.showsPlaces && window.hidesPlaces)
        window.togglePlaces()
        #expect(window.hasPlacesOpen)
    }

    @Test func inAColumnTheListMovesThePageAside() {
        let window = WindowState()
        window.arrange(.column)
        #expect(!window.showsPlaces)
        window.togglePlaces()
        #expect(window.showsPlaces && !window.hasPlacesOpen && window.page == .places)
        window.togglePlaces()
        #expect(!window.showsPlaces && window.page == .today)
    }

    /// A swipe on the page beside the list ends as a press on it too.
    @Test(arguments: [PageLayout.column, .places])
    func closingTheListTwiceLeavesItClosed(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        if !window.showsPlaces { window.togglePlaces() }
        window.closePlaces()
        window.closePlaces()
        #expect(!window.showsPlaces)
    }

    @Test func aPushedListOpensBesideThePageWhenTheWindowGrows() {
        let window = WindowState()
        window.arrange(.column)
        window.togglePlaces()
        window.arrange(.places)
        #expect(window.hasPlacesOpen && window.page == .today)
        window.arrange(.column)
        #expect(!window.showsPlaces)
    }

    @Test(arguments: [PageLayout.phone, .column, .places])
    func theChartStaysOpenInEveryWidth(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(.column)
        window.page = .chart
        window.arrange(layout)
        #expect(window.page == .chart)
    }

    @Test(arguments: [PageLayout.column, .places])
    func onlyOneThingStandsInThePlaceOfThePage(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.page = .chart
        window.isShowingMap = true
        #expect(window.wideCover(hasWeather: true) == .map && window.page == .today)
        window.page = .chart
        #expect(window.wideCover(hasWeather: true) == .chart && !window.isShowingMap)
        window.close(.chart)
        #expect(window.wideCover(hasWeather: true) == nil)
    }

    @Test func aPushedListAndAMapTakeTurns() {
        let window = WindowState()
        window.arrange(.column)
        window.togglePlaces()
        window.isShowingMap = true
        #expect(!window.showsPlaces && window.isShowingMap)
        window.togglePlaces()
        #expect(window.showsPlaces && !window.isShowingMap)
    }

    @Test(arguments: [PageLayout.column, .places])
    func aMapOverThePlacesOfAPhoneGoesOnInAWideWindow(_ layout: PageLayout) {
        let window = WindowState()
        window.page = .places
        window.isShowingMap = true
        #expect(window.page == .places)
        window.arrange(layout)
        #expect(window.isShowingMap && window.page == .today)
    }

    @Test func aSearchBringsThePushedListAndLeavesWithIt() {
        let window = WindowState()
        window.arrange(.column)
        window.isFinding = true
        #expect(window.showsPlaces)
        window.isFinding = false
        #expect(window.showsPlaces)
        window.isFinding = true
        window.closePlaces()
        #expect(!window.showsPlaces && !window.isFinding)
    }

    @Test func aSearchBringsAClosedListOnlyForItself() {
        let window = WindowState()
        window.arrange(.places)
        window.togglePlaces()
        window.isFinding = true
        #expect(window.hasPlacesOpen)
        window.isFinding = false
        #expect(!window.showsPlaces)
        window.isFinding = true
        window.togglePlaces()
        #expect(!window.showsPlaces && window.hidesPlaces && !window.isFinding)
    }

    @Test func aSearchGoesOnInAnotherWidth() {
        let window = WindowState()
        window.isFinding = true
        #expect(window.page == .today)
        window.arrange(.column)
        #expect(window.isFinding && window.showsPlaces)
        window.arrange(.places)
        #expect(window.isFinding && window.hasPlacesOpen && window.page == .today)
        window.arrange(.phone)
        #expect(window.isFinding && window.page == .today)
    }
}
