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

    /// Beside a chart it takes the arrow keys only when somebody asked for it.
    @Test func theListKnowsWhetherItCameWithTheWidth() {
        let window = WindowState()
        window.arrange(.column)
        window.page = .chart
        window.arrange(.places)
        #expect(window.showsPlaces && window.page == .chart && window.isListFromWidth)
        window.togglePlaces()
        window.togglePlaces()
        #expect(window.showsPlaces && !window.isListFromWidth)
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

    // MARK: A chart without weather

    /// What each kind of page says for a state.
    private func sentences(_ state: WeatherModel.State, isQuiet: Bool) -> [String?] {
        [
            WaitingScene(state, isQuiet: isQuiet).map { String(localized: $0.sentence) },
            PageScene(state, isQuiet: isQuiet, before: nil).sentence.map { String(localized: $0) },
        ]
    }

    /// Beside the list the chart goes on with the place that was chosen there. Everywhere else its page comes.
    @Test func aPlaceChosenBesideTheChartKeepsIt() {
        for layout in [PageLayout.phone, .column, .places, .chart] {
            for hidesPlaces in [false, true] {
                let window = WindowState()
                window.hidesPlaces = hidesPlaces
                window.arrange(layout)
                window.page = .chart
                window.showWeather()
                #expect((window.page == .chart) == (layout == .places && !hidesPlaces))
            }
        }
    }

    @Test(arguments: [PageLayout.phone, .column, .places])
    func aPlaceThatIsChosenEndsTheMapAndTheList(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        if layout != .places { window.page = .places }
        window.showWeather()
        #expect(window.page == .today)
        window.isShowingMap = true
        window.showWeather()
        #expect(window.page == .today && !window.isShowingMap)
    }

    @Test func aLargeWindowWithoutAPlaceHasNoListBesideIt() {
        for layout in [PageLayout.phone, .column, .places, .chart] {
            #expect(layout.arranged(hasPlaces: true) == layout)
            #expect(layout.arranged(hasPlaces: false) == (layout == .places ? .column : layout))
        }
    }

    /// Another place that was chosen beside it, or a new answer in place of one that ran out.
    @Test(arguments: [PageLayout.phone, .column, .places, .chart])
    func aShortGapKeepsTheChart(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.page = .chart
        sentences(.loading(isSlow: false), isQuiet: true).forEach(window.pageTells)
        window.pageTells(nil)
        #expect(window.page == .chart)
    }

    /// It failed, ran out, or takes longer. Then nothing opens by itself when the weather is back.
    @Test(arguments: [PageLayout.phone, .column, .places, .chart], [
        WeatherModel.State.loading(isSlow: false), .loading(isSlow: true), .failed(.offline),
        .failed(.notPermitted(detail: "")), .failed(.unavailable(detail: "")),
    ])
    func aPageThatSaysWhyClosesTheChart(_ layout: PageLayout, _ state: WeatherModel.State) {
        // A failure is told at once, a wait after its first moment.
        for sentence in sentences(state, isQuiet: state != .loading(isSlow: false)) {
            let window = WindowState()
            window.arrange(layout)
            window.page = .chart
            window.pageTells(sentence)
            window.pageTells(nil)
            #expect(window.page == .today)
        }
    }

    /// "My location" was chosen beside it, and nobody knows where that is.
    @Test(arguments: StartScene.allCases)
    func aSearchForTheDeviceClosesTheChart(_ start: StartScene) {
        let window = WindowState()
        window.page = .chart
        window.pageTells(String(localized: start.sentence))
        #expect(window.page == .today)
    }

    @Test func noSentenceClosesTheList() {
        let window = WindowState()
        window.page = .places
        window.pageTells("The weather is unavailable right now.")
        #expect(window.page == .places)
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

    /// Turned back it is where it was, so on its side it keeps the order it has upright.
    @Test func aPhoneOnItsSideShowsOverTheListWhatIsOverItUpright() {
        let window = WindowState()
        window.page = .places
        window.isFinding = true
        window.findWords = "Brati"
        window.arrange(.chart)
        #expect(window.showsPlaces && !window.hasPlacesOpen && window.wideCover(hasWeather: true) == .chart)
        window.isShowingMap = true
        #expect(!window.showsPlaces && window.wideCover(hasWeather: true) == .map)
        window.isShowingMap = false
        #expect(window.showsPlaces && window.isFinding && window.findWords == "Brati")
        window.isFinding = false
        #expect(window.showsPlaces)
        window.closePlaces()
        window.closePlaces()
        #expect(!window.showsPlaces && window.page == .today)
    }

    @Test func aSearchBringsTheListOnItsSideAndTakesItAlong() {
        let window = WindowState()
        window.arrange(.chart)
        window.isFinding = true
        #expect(window.showsPlaces && window.page == .today)
        window.isFinding = false
        #expect(!window.showsPlaces)
        window.isFinding = true
        window.togglePlaces()
        #expect(!window.showsPlaces && !window.isFinding && window.page == .today)
    }

    @Test func onItsSideTheChartIsClosedOnlyWhereItWasOpened() {
        let window = WindowState()
        window.arrange(.chart)
        #expect(window.wideCover(hasWeather: false) == nil)
        #expect(!window.canClose(.chart) && window.canClose(.map))
        window.page = .chart
        #expect(window.canClose(.chart))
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

    /// Its view would go, and with it a new name that is being typed or the order that is being changed.
    @Test func aListWithSomethingUnderWayComesAlongWhenAnIPadIsTurned() {
        let window = WindowState()
        window.arrange(.places)
        window.isListBusy = true
        window.arrange(.column)
        #expect(window.showsPlaces && window.page == .places)
        window.hidesPlaces = true
        window.arrange(.places)
        #expect(window.showsPlaces && window.page == .today)
        window.isListBusy = false
        window.arrange(.column)
        #expect(!window.showsPlaces)
    }

    @Test func aMapStaysWhenAnIPadWithABusyListIsTurned() {
        let window = WindowState()
        window.arrange(.places)
        window.isShowingMap = true
        window.isListBusy = true
        window.arrange(.column)
        #expect(window.isShowingMap && window.page == .today)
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

    @Test func whatTheMapShowedIsForgottenWithIt() throws {
        let window = WindowState()
        window.isShowingMap = true
        window.mapSight = MapSight(
            middle: try #require(Coordinate(latitude: 48, longitude: 45)), pointsPerDegree: 6)
        window.arrange(.chart)
        #expect(window.mapSight != nil)
        window.isShowingMap = false
        #expect(window.mapSight == nil)
    }

    @Test func aMapCountsAsMovedOnceThatCanBeSeen() throws {
        func sight(_ longitude: Double, _ scale: Double) throws -> MapSight {
            MapSight(middle: try #require(Coordinate(latitude: 0, longitude: longitude)), pointsPerDegree: scale)
        }
        let first = try sight(179.9, 6)
        #expect(try sight(-179.9, 6.05).isLike(first))
        #expect(try !sight(178, 6).isLike(first))
        #expect(try !sight(179.9, 7).isLike(first))
    }

    private func pin() throws -> Place {
        Place(
            kind: .pin(id: UUID(), name: "Cottage", near: nil),
            coordinate: try #require(Coordinate(latitude: 49.43, longitude: 14.02)))
    }

    /// With the menu command, which can be used over them. The list would change behind them, unseen.
    @Test(arguments: [PageLayout.phone, .chart, .column, .places])
    func theListComesAndGoesInFrontOfTheSettings(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        let wasShown = window.showsPlaces
        window.isShowingSettings = true
        window.togglePlaces()
        #expect(!window.isShowingSettings && window.showsPlaces != wasShown)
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

    // MARK: What comes to the front

    @Test func everyPageAndSheetOfAPhoneArrives() {
        let window = WindowState()
        let ways: [(Double, (WindowState) -> Void)] = [
            (0.56, { $0.page = .places }), (0.56, { $0.isShowingSettings = true }),
            (0.42, { $0.isShowingSettings = false }), (0.56, { $0.isShowingMap = true }), (0.56, { $0.page = .today }),
            (0.42, { $0.isShowingMap = false }), (0.4, { $0.page = .chart }), (0.4, { $0.page = .today }),
            (0.56, { $0.isShowingWarnings = true }), (0.56, { $0.isFinding = true }),
        ]
        for (time, way) in ways {
            let old = window.front
            way(window)
            #expect(window.front != old)
            #expect(window.front.arrival(after: old, isPhone: window.layout == .phone) == time)
        }
    }

    // MARK: The weather on the road

    @Test(arguments: [PageLayout.phone, .chart, .column, .places])
    func theRoadEndsWhatWouldLieUnderIt(_ layout: PageLayout) {
        let ways: [(WindowState) -> Void] = [
            { $0.isFinding = true }, { $0.isShowingSettings = true }, { $0.isShowingMap = true },
            { $0.isShowingWarnings = true }, { $0.page = .chart },
        ]
        for way in ways {
            let window = WindowState()
            window.arrange(layout)
            way(window)
            window.isShowingRoad = true
            #expect(window.isShowingRoad && window.page != .chart)
            #expect(!window.isFinding && !window.isShowingSettings && !window.isShowingMap && !window.isShowingWarnings)
        }
    }

    @Test(arguments: [PageLayout.phone, .chart, .column, .places])
    func whatIsOpenedFromAMenuEndsTheRoad(_ layout: PageLayout) {
        let ways: [(WindowState) -> Void] = [
            { $0.isFinding = true }, { $0.isShowingSettings = true }, { $0.isShowingMap = true },
            { $0.isShowingWarnings = true }, { $0.toggleChart() }, { $0.togglePlaces() }, { $0.showWeather() },
            { $0.closeAll(keepsWarnings: false) }, { $0.closeAll(keepsWarnings: true) },
        ]
        for way in ways {
            let window = WindowState()
            window.arrange(layout)
            window.isShowingRoad = true
            way(window)
            #expect(!window.isShowingRoad)
        }
    }

    @Test func theChartComesOutFromUnderTheRoad() {
        let window = WindowState()
        window.page = .chart
        window.isShowingRoad = true
        window.toggleChart()
        #expect(window.page == .chart && !window.isShowingRoad)
    }

    /// The command says "Show Places" then.
    @Test(arguments: [PageLayout.phone, .chart, .column, .places], [false, true])
    func theListComesOutFromUnderTheRoad(_ layout: PageLayout, wasOpen: Bool) {
        let window = WindowState()
        window.arrange(layout)
        if window.showsPlaces != wasOpen { window.togglePlaces() }
        window.isShowingRoad = true
        window.togglePlaces()
        #expect(window.showsPlaces && !window.isShowingRoad)
    }

    @Test func afterTheRoadTheListIsAsItWas() throws {
        let window = WindowState()
        window.page = .places
        (window.renaming, window.newName, window.isEditingPlaces) = (try pin(), "Cottage", true)
        window.isShowingRoad = true
        window.isShowingRoad = false
        #expect(window.page == .places && window.renaming != nil && window.newName == "Cottage")
        #expect(window.isEditingPlaces)
    }

    @Test func theListRestsUnderTheRoad() {
        let window = WindowState()
        window.page = .places
        #expect(window.isListAtRest)
        window.isShowingRoad = true
        #expect(!window.isListAtRest)
    }

    @Test func thePageRestsUnderTheRoad() {
        let window = WindowState()
        #expect(!window.isCovered && !window.isSceneCovered)
        window.isShowingRoad = true
        #expect(window.isCovered && window.isSceneCovered)
        window.isShowingRoad = false
        #expect(!window.isCovered && !window.isSceneCovered)
    }

    @Test func theRoadStaysInEveryWidth() {
        let window = WindowState()
        window.page = .places
        window.isShowingRoad = true
        for layout in [PageLayout.chart, .column, .places, .column, .phone] {
            window.arrange(layout)
            #expect(window.isShowingRoad)
        }
    }

    @Test(arguments: [PageLayout.phone, .chart, .column, .places])
    func theRoadArrivesInEveryWindow(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        let isPhone = layout == .phone
        for isShown in [true, false] {
            let old = window.front
            window.isShowingRoad = isShown
            #expect(window.front != old && window.front.arrival(after: old, isPhone: isPhone) == 0.4)
        }
        window.isShowingSettings = true
        let old = window.front
        window.isShowingRoad = true
        #expect(window.front.arrival(after: old, isPhone: isPhone) == (isPhone ? 0.42 : 0.4))
    }

    /// The field lies on the page that stands there already.
    @Test func aSearchOnThePlacesBringsNoPage() {
        for layout in [PageLayout.phone, .column, .places] {
            let window = WindowState()
            window.arrange(layout)
            if !window.showsPlaces { window.togglePlaces() }
            let old = window.front
            window.isFinding = true
            #expect(window.front == old)
        }
    }

    @Test func inAWideWindowTheListTakesLongerThanWhatFades() {
        let window = WindowState()
        window.arrange(.column)
        var old = window.front
        window.togglePlaces()
        #expect(window.front.arrival(after: old, isPhone: window.layout == .phone) == 0.38)
        window.togglePlaces()
        old = window.front
        window.page = .chart
        #expect(window.front.arrival(after: old, isPhone: window.layout == .phone) == 0.3)
    }

    @Test func noFingerPressesAPageThatHasYetToArrive() {
        let window = WindowState()
        var shield = Shield()
        shield.end(shield.begin(), at: window.front)
        #expect(shield.isDown(at: window.front))
        // At once, before anybody was told of the change.
        window.isShowingSettings = true
        #expect(!shield.isDown(at: window.front))
        let opened = shield.begin()
        window.isShowingSettings = false
        let closed = shield.begin()
        // The end of the first one is not that of the second.
        shield.end(opened, at: window.front)
        #expect(!shield.isDown(at: window.front))
        shield.end(closed, at: window.front)
        #expect(shield.isDown(at: window.front))
    }

    @Test(arguments: [PageLayout.chart, .column, .places])
    func pressedTwiceTheListStaysOpenOrClosed(_ layout: PageLayout) {
        let window = WindowState()
        window.arrange(layout)
        window.closePlaces()
        window.closePlaces()
        #expect(!window.showsPlaces)
        window.openPlaces()
        window.openPlaces()
        #expect(window.showsPlaces)
    }

    @Test("Only the strip of the place that the page's sky is about is clear")
    func skyOfThePlace() {
        let window = WindowState()
        #expect(window.hasSky(of: "town-1"), "The page has told nothing yet")
        window.skyPlace = "town-1"
        #expect(window.hasSky(of: "town-1"))
        #expect(!window.hasSky(of: "town-2"), "It was just chosen, and the page still has the sky of the one before")
    }
}
