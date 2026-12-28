import CoreGraphics
import Testing
import WeatherFrogKit

/// A strip and a widget show a part of the sky that the page shows.
struct SmallSkyTests {
    private static let size = CGSize(width: 402, height: 128)
    private static let words = CGRect(x: 20, y: 22, width: 90.4, height: 40)
    private static let number = CGRect(x: 310, y: 20, width: 72, height: 50)

    private func strip(_ weather: SkyWeather, aside: CGVector = .zero, isMirrored: Bool = false) -> SmallSky {
        SmallSky(
            strip: weather, isDark: false, size: Self.size, aside: aside, words: Self.words, number: Self.number,
            isMirrored: isMirrored)
    }

    @Test(arguments: SkyRoomTests.Look.all)
    func theSlitLiesInTheSkyOfThePage(look: SkyRoomTests.Look) {
        for dy: CGFloat in [-12, 18] {
            let sky = strip(look.weather, aside: CGVector(dx: 20, dy: dy))
            #expect(sky.top >= 0 && sky.top + Self.size.height <= sky.room.rim + 60)
            let slit: CGFloat = SmallSky.slit(look.weather, rim: sky.room.rim) + dy
            #expect(sky.top == slit)
        }
    }

    /// With the largest text a strip is as high as half a page. At its foot there was no sky.
    @Test(arguments: SkyRoomTests.Look.all, [252, 436, 700] as [CGFloat])
    func aHighStripIsFullOfSky(look: SkyRoomTests.Look, height: CGFloat) {
        let sky = SmallSky(
            strip: look.weather, isDark: false, size: CGSize(width: 402, height: height),
            aside: CGVector(dx: 0, dy: 18), words: Self.words, number: Self.number, isMirrored: false)
        #expect(sky.top >= 0 && sky.size.height >= height)
        #expect(sky.top + sky.size.height <= sky.room.size.height)
    }

    /// Or it would be painted again and again while the strips are laid out.
    @Test(arguments: SkyRoomTests.Look.all)
    func aHairOfDifferenceIsNoOtherPicture(look: SkyRoomTests.Look) {
        let one = strip(look.weather)
        let other = SmallSky(
            strip: look.weather, isDark: false, size: Self.size, aside: .zero,
            words: Self.words.insetBy(dx: 0.1, dy: 0), number: Self.number, isMirrored: false)
        #expect(one == other)
        let lower = SmallSky(
            strip: look.weather, isDark: false, size: CGSize(width: Self.size.width, height: Self.size.height - 6),
            aside: .zero, words: Self.words, number: Self.number, isMirrored: false)
        #expect(one == lower)
    }

    @Test func placesLookAtDifferentPartsButAlwaysAtTheSame() {
        let all = ["Prague", "Oslo", "Brno", "Tokyo", "Zlín"].map(SmallSky.aside)
        #expect(Set(all.map(\.dx)).count > 3)
        #expect(all.allSatisfy { abs($0.dx) <= SmallSky.mostAside && abs($0.dy) <= 18 })
        #expect(SmallSky.aside(of: "Oslo") == all[1])
    }

    @Test func fromTheRightTheCloudsStandOnTheOtherSide() throws {
        let weather = try #require(SkyRoomTests.Look.all.first { $0.name == "partly" }).weather
        let left = try #require(strip(weather).room.free)
        let right = try #require(strip(weather, isMirrored: true).room.free)
        #expect(left.upperBound == Self.size.width && right.lowerBound == 0)
        #expect(left.lowerBound == Self.size.width - right.upperBound)
    }
}
