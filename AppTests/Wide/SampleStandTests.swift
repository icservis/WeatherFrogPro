import CoreGraphics
import Testing

struct SampleStandTests {
    @Test(arguments: WideWindow.all)
    func itStandsOnTheEdgeOfTheSheet(window: WideWindow) throws {
        let stand = try #require(SampleStand(on: window.stage, label: 190, mark: 190, hasPlaces: true))
        #expect(stand.x == window.stage.margin - 4 && stand.y == window.rim - 6)
    }

    /// As on a phone, unless a list beside the page shows weather.
    @Test func withoutWeatherItIsThereForTheList() {
        let open = WideWindow.all[0].stage
        var column = WideWindow.all[1].stage
        #expect(SampleStand(on: open, label: 190, mark: nil, hasPlaces: true) != nil)
        #expect(SampleStand(on: open, label: 190, mark: nil, hasPlaces: false) == nil)
        #expect(SampleStand(on: column, label: 190, mark: nil, hasPlaces: true) == nil)
        column.isPushed = true
        #expect(SampleStand(on: column, label: 190, mark: nil, hasPlaces: true)?.y == column.markTop + 8)
    }

    /// Beside the pushed list of a Mac it is always in sight: behind the mark, or over the name.
    @Test(arguments: [680.0, 744, 834, 980], [185.0, 230])
    func besideTheListOfAMac(width: CGFloat, label: CGFloat) throws {
        var stage = WideStage(size: CGSize(width: width, height: 760), hasPlacesOpen: false, isMac: true)
        stage.isPushed = true
        let stand = try #require(SampleStand(on: stage, label: label, mark: 190, hasPlaces: true))
        #expect(stand.x + label <= stage.sight + 8)
        #expect(stand.y == stage.markTop + 8 || stand.y >= 0 && stand.y + 28 <= stage.wordsTop)
    }

    /// And of an iPad, whose clock stands over the name. It is neither on that nor on the words nor on the frog.
    @Test(arguments: [680.0, 744, 834, 980], [669.0, 744, 1000, 1133])
    func besideTheListOfAnIPad(width: CGFloat, height: CGFloat) throws {
        for safeTop in [0.0, 24, 32] {
            for foot in [90.0, 140, 190] {
                var stage = WideStage(
                    size: CGSize(width: width, height: height), hasPlacesOpen: false, isMac: false, safeTop: safeTop)
                stage.isPushed = true
                stage.wordsFoot = foot
                let stand = try #require(SampleStand(on: stage, label: 230, mark: 190, hasPlaces: true))
                #expect(stand.x + 230 <= stage.sight + 8)
                #expect(stand.y >= foot && stand.y + 28 <= stage.height)
                #expect(stand.y + 28 <= stage.frogTop || stand.y >= stage.rim + 0.1 * stage.frogWidth)
            }
        }
    }
}
