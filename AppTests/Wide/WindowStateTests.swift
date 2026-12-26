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
}
