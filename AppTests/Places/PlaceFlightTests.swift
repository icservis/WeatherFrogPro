import CoreGraphics
import Testing

struct PlaceFlightTests {
    private static let list = FrogStand(x: 160, rim: 156, width: 230)
    private static let today = FrogStand(x: 62, rim: 408, width: 320)
    private static let strip = CGRect(x: 0, y: 510, width: 402, height: 128)
    private static let size = CGSize(width: 402, height: 874)

    private func flight(_ way: PlaceFlight.Way, strip: CGRect? = strip) -> PlaceFlight {
        PlaceFlight(way: way, size: Self.size, start: way == .opens ? Self.list : Self.today, strip: strip)
    }

    private func end(_ way: PlaceFlight.Way) -> FrogStand { way == .opens ? Self.today : Self.list }

    @Test(arguments: [PlaceFlight.Way.opens, .closes])
    func theFrogGoesFromOneEdgeToTheOtherWithoutAJump(way: PlaceFlight.Way) {
        let flight = flight(way)
        #expect(flight.picture(at: 0, end: end(way)).frog == flight.start)
        #expect(flight.picture(at: 1, end: end(way)).frog == end(way))
        var last = flight.start.rim
        for step in 1...35 {
            let rim = flight.picture(at: CGFloat(step) / 35, end: end(way)).frog.rim
            #expect(abs(rim - last) < 30)
            last = rim
        }
    }

    @Test func onArrivalOnlyAFewPointsAreLeft() {
        for way in [PlaceFlight.Way.opens, .closes] {
            let frog = flight(way).picture(at: PlaceFlight.arrival, end: end(way)).frog
            #expect(abs(frog.rim - end(way).rim) < 5)
        }
    }

    @Test func theStripGrowsToTheWholeScreen() {
        let flight = flight(.opens)
        let first = flight.picture(at: 0, end: Self.today)
        #expect(first.sky == Self.strip)
        #expect(first.skyCorner == Stage.corner)
        #expect(first.slit == 1)
        #expect(first.paperOpacity == 0)
        let last = flight.picture(at: 1, end: Self.today)
        #expect(last.sky.minY == 0)
        #expect(last.sky.maxY >= Self.today.rim + Stage.corner)
        #expect(last.skyCorner == 0)
        // The same light as on the page: its fields end at the edge of the sheet.
        #expect(last.skyUnit == Self.today.rim)
        #expect(last.slit == 0)
        #expect(last.paperOpacity == 1)
    }

    @Test func itShrinksBackToTheStrip() {
        let last = flight(.closes).picture(at: 1, end: Self.list)
        #expect(last.sky.minY == Self.strip.minY)
        #expect(last.skyCorner == Stage.corner)
        #expect(last.skyUnit == Self.strip.height - PlaceFlight.stripFoot)
        #expect(last.slit == 1)
    }

    /// With room beside the page the sky ends as wide and as high as the window, and begins as wide as the strip.
    @Test(arguments: [PageSides(trailing: 84), PageSides(leading: 84)])
    func theSkyGrowsIntoTheRoomBesideThePage(sides: PageSides) {
        let window = CGSize(width: 466, height: 678), page = window.width - sides.width
        let strip = CGRect(x: 0, y: 200, width: page, height: 128)
        func sky(_ way: PlaceFlight.Way, at time: CGFloat) -> CGRect {
            let start = way == .opens ? Self.list : Self.today
            return PlaceFlight(way: way, size: window, sides: sides, start: start, strip: strip)
                .picture(at: time, end: end(way)).sky
        }
        for sky in [sky(.opens, at: 0), sky(.closes, at: 1)] {
            #expect(sky.minX == sides.leading && sky.width == page && sky.minY == strip.minY)
        }
        for sky in [sky(.opens, at: 1), sky(.closes, at: 0)] {
            // What fades out at its foot lies under the window.
            #expect(sky == CGRect(x: 0, y: 0, width: window.width, height: window.height + PlaceFlight.fade))
        }
    }

    /// The pages change only while neither can be seen.
    @Test(arguments: [PlaceFlight.Way.opens, .closes])
    func thePagesChangeUnderCover(way: PlaceFlight.Way) {
        let flight = flight(way)
        #expect(!flight.showsNew(at: 0))
        #expect(flight.showsNew(at: 1))
        for step in 0...100 where flight.showsNew(at: CGFloat(step) / 100) {
            let picture = flight.picture(at: CGFloat(step) / 100, end: end(way))
            #expect(picture.paperOpacity == 1)
            #expect(picture.skyOpacity == 1)
            #expect(picture.cover == 1)
            break
        }
    }

    /// While they are not whole, sky and sheet are so together. Only a strip that grows is there before the sheet.
    @Test(arguments: [PlaceFlight.Way.opens, .closes], [true, false])
    func theSkyIsNeverSeenThroughTheSheet(way: PlaceFlight.Way, hasStrip: Bool) {
        let flight = flight(way, strip: hasStrip ? Self.strip : nil)
        for step in 0...100 where way == .closes || !hasStrip {
            #expect(flight.picture(at: CGFloat(step) / 100, end: end(way)).paperOpacity == 1)
        }
    }

    @Test func aTownFromTheSearchHasNoStrip() {
        let first = flight(.opens, strip: nil).picture(at: 0, end: Self.today)
        #expect(first.cover == 0)
        let last = flight(.opens, strip: nil).picture(at: 1, end: Self.today)
        #expect(last.cover == 1 && last.skyOpacity == 1)
        #expect(last.sky.minY == 0)
    }
}
