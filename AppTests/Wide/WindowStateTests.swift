import Foundation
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
    func aMapEndsTheSearchItWasOpenedFrom(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.isFinding = true
        window.isShowingMap = true
        #expect(window.isShowingMap && !window.isFinding && window.showsPlaces == (layout == .places))
    }

    /// On a phone it lies over the search, which is still there when it closes.
    @Test(arguments: [PageLayout.column, .places])
    func aMapOverTheSearchOfAPhoneEndsItOnlyInAWideWindow(_ layout: PageLayout) {
        let window = WindowState()
        window.isFinding = true
        window.isShowingMap = true
        #expect(window.isFinding)
        window.arrange(layout)
        #expect(window.isShowingMap && !window.isFinding)
    }

    @Test func aListThatGoesLeavesTheWordsOfTheNextOne() {
        let window = WindowState()
        let (old, new) = (UUID(), UUID())
        window.setListWords(old, [.zero])
        window.setListWords(new, [.zero, .zero])
        window.setListWords(old, nil)
        #expect(window.listWords?.places.count == 2)
        window.setListWords(new, nil)
        #expect(window.listWords == nil)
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

    /// With a menu command it may begin over anything. In a large window the list has it beside the page.
    @Test(arguments: [PageLayout.column, .places])
    func nothingLiesOverASearch(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        for cover in [WideCover.chart, .map] {
            if cover == .chart { window.page = .chart } else { window.isShowingMap = true }
            window.isShowingSettings = true
            window.isFinding = true
            #expect(window.showsPlaces && !window.isShowingSettings)
            #expect(window.wideCover(hasWeather: true) == (layout == .column ? nil : cover))
            window.isFinding = false
        }
    }

    /// Its menu command works over everything, too, and closes what it has opened.
    @Test(arguments: [PageLayout.phone, .column, .places])
    func theChartComesOutFromUnderEverything(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.isFinding = true
        (window.isShowingSettings, window.isShowingMap, window.isShowingWarnings) = (true, true, true)
        window.toggleChart()
        #expect(window.page == .chart && !window.isFinding)
        #expect(!window.isShowingSettings && !window.isShowingMap && !window.isShowingWarnings)
        window.toggleChart()
        #expect(window.page == .today)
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

    // MARK: On a phone

    /// The menu command and its shortcut work over everything.
    @Test(arguments: [PageLayout.phone, .chart])
    func aSearchComesOutFromUnderEverything(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.page = .chart
        (window.isShowingSettings, window.isShowingMap, window.isShowingWarnings) = (true, true, true)
        window.isFinding = true
        #expect(window.isFinding && window.page == .today)
        #expect(!window.isShowingSettings && !window.isShowingMap && !window.isShowingWarnings)
    }

    @Test func aMapOverASearchLeavesItOn() {
        let window = WindowState()
        window.isFinding = true
        window.findWords = "Brati"
        window.isShowingMap = true
        #expect(window.isFinding && window.findWords == "Brati")
    }

    @Test func whatIsUnderWayInTheListOutlivesTurningThePhone() throws {
        let window = WindowState()
        window.page = .places
        window.isEditingPlaces = true
        window.renaming = try pin()
        window.newName = "Hut"
        window.isFinding = true
        window.findWords = "Brati"
        window.arrange(.chart)
        window.arrange(.phone)
        #expect(window.isEditingPlaces && window.renaming != nil && window.newName == "Hut")
        #expect(window.findWords == "Brati")
        window.isFinding = false
        #expect(window.findWords.isEmpty && window.newName == "Hut")
        window.renaming = nil
        #expect(window.newName == nil)
    }

    @Test(arguments: [false, true])
    func theListComesAsItIsAtRest(forASearch: Bool) throws {
        let window = WindowState()
        window.page = .places
        window.isEditingPlaces = true
        window.renaming = try pin()
        window.page = .today
        if forASearch { window.isFinding = true } else { window.page = .places }
        #expect(!window.isEditingPlaces && window.renaming == nil)
    }

    /// Only then a position that was asked for in the list opens its weather.
    @Test func theListIsAtRestWithNothingUnderWayOrOverIt() throws {
        let window = WindowState()
        #expect(!window.isListAtRest)
        window.page = .places
        #expect(window.isListAtRest)
        window.isFinding = true
        #expect(!window.isListAtRest)
        window.isFinding = false
        #expect(window.isListAtRest)
        window.renaming = try pin()
        #expect(!window.isListAtRest)
        window.renaming = nil
        window.isShowingMap = true
        #expect(!window.isListAtRest)
        window.isShowingMap = false
        window.isShowingSettings = true
        #expect(!window.isListAtRest)
    }

    private func pin() throws -> Place {
        Place(
            kind: .pin(id: UUID(), name: "Cottage", near: nil),
            coordinate: try #require(Coordinate(latitude: 49.43, longitude: 14.02)))
    }

    /// A phone on its side has no page of Today, which has to find them again.
    @Test func whatIsOpenOnTodayIsKeptForItsPlace() {
        let window = WindowState()
        let (prague, oslo) = ("town-1", "town-2")
        window.rowsRest(for: prague).day = .distantPast
        #expect(window.rowsRest(for: prague).day == .distantPast)
        #expect(window.rowsRest(for: oslo).day == nil)
        #expect(window.rowsRest(for: prague).day == nil)
    }
}
