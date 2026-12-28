import Foundation
import QuartzCore
import Testing
import WeatherFrogKit

/// The sky of wide windows.
@Suite struct WideAirTests {
    /// As the page asks for it, without a page.
    private static func room(
        _ size: CGSize, list: Bool, isMirrored: Bool = false, scale: CGFloat = 2
    ) -> WideSkyRoom {
        let start: CGFloat = list ? 334 : 32, rim = max(240, size.height * 0.4)
        let number = CGRect(
            x: (start + size.width) * (list ? 0.55 : 0.5), y: rim * 0.14, width: min(360, size.width * 0.35),
            height: rim * 0.7)
        let words = CGRect(x: start, y: 48, width: 200, height: 120)
        let tools = CGRect(x: size.width - 184, y: 36, width: 156, height: 44)
        func place(_ rect: CGRect) -> CGRect { isMirrored ? rect.mirrored(in: size.width) : rect }
        return WideSkyRoom(
            size: size, rim: rim, number: place(number), words: place(words), tools: place(tools),
            isMirrored: isMirrored, scale: scale)
    }

    private static let sizes = [
        CGSize(width: 680, height: 480), CGSize(width: 834, height: 1194), CGSize(width: 1194, height: 834),
        CGSize(width: 1440, height: 900), CGSize(width: 2560, height: 1600),
    ]
    private static let rooms = sizes.flatMap { size in
        [false, true].flatMap { mirrored in
            (size.width > 1000 ? [false, true] : [false]).map { room(size, list: $0, isMirrored: mirrored) }
        }
    }

    @Test(arguments: SkyRoomTests.Look.all)
    func everythingHasItsPlaceInEveryWindow(look: SkyRoomTests.Look) {
        for room in Self.rooms {
            let air = WideAir(look.weather, in: room, isDark: look.isDark)
            let veils = air.veils(small: [room.words], number: room.number, gone: [])
            #expect(!air.sky.fields.isEmpty)
            for veil in veils {
                #expect(Set(veil.drifts.map(\.id)).count == veil.drifts.count, "\(veil.id)")
                for drift in veil.drifts {
                    #expect(drift.frame.width > 0 && drift.frame.height > 0, "\(drift.id) \(room.size)")
                    #expect(drift.frame.minX.isFinite && drift.frame.minY.isFinite)
                }
            }
        }
    }

    /// Among the drops it would fade beside the words, and it belongs to the room, not to the world.
    @Test func aBoltStandsOnceAmongTheClouds() throws {
        let weather = SkyWeather(
            backdrop: .rain, cloud: 1, fall: .rain, strength: 0.8, hasLightning: true, sunHeight: 40)
        for room in Self.rooms {
            let sky = WideAir(weather, in: room, isDark: false).sky
            #expect(!sky.bold.contains { $0.id == "bolt" })
            let bolts = sky.clouds.filter { $0.id == "bolt" }
            #expect(bolts.count == 1 && bolts.first?.isMirrored == room.isMirrored, "\(room.size)")
            let frame = try #require(bolts.first).frame
            #expect(frame.minX > 0 && frame.maxX < room.size.width && frame.minY > 0, "\(frame) in \(room.size)")
        }
    }

    /// An open iPhone, on its side and upright, has no more memory than any other: with the frog the page
    /// stays under 40 megabytes.
    @Test(arguments: [(CGSize(width: 951, height: 669), 84.0, 475.5), (CGSize(width: 669, height: 951), 0, nil)])
    @MainActor func aStormOnAnOpenPhoneIsNotTooLarge(size: CGSize, bar: CGFloat, fold: CGFloat?) throws {
        let weather = SkyWeather(
            backdrop: .rain, cloud: 1, fall: .rain, strength: 0.8, hasLightning: true, sunHeight: 40)
        let stage = WideStage(size: size, hasPlacesOpen: false, isMac: false, bar: bar, fold: fold)
        var room = Self.room(size, list: false, scale: 3)
        room.rim = WideLight(stage, isMirrored: false).depth
        let air = WideAir(weather, in: room, isDark: false)
        let sheet = (0..<min(2, Int(stage.sheetWidth / 360))).flatMap {
            AirSplashes.drifts(weather, width: 360, seed: $0 * 10)
        }
        let drifts = air.veils(small: [], number: .zero, gone: []).flatMap(\.drifts) + air.sky.before + sheet
        var bytes = 0
        for picture in Set(drifts.map(\.picture)) {
            if picture.name.hasPrefix("SkyAir") {
                // Two pixels to a point, of its catalogue's picture and the few columns that come once more.
                let frame = try #require(drifts.first { $0.picture == picture }).frame
                #expect(picture.name.contains("Large") == false)
                bytes += Int(frame.width * 2 * frame.height * 2) * 4
            } else {
                let image = try #require(picture.paint(), "\(picture.name)")
                bytes += image.bytesPerRow * image.height
            }
        }
        #expect(bytes < 32_000_000, "\(bytes)")
    }

    /// Clouds are pictures: nothing of them may be drawn larger than they are.
    @Test(arguments: SkyRoomTests.Look.all)
    func noCloudIsLargerThanItsPicture(look: SkyRoomTests.Look) {
        let widths: [(name: String, pixels: CGFloat)] = [
            ("SkyAirCumulusWide", 1080), ("SkyAirCumulusSmall", 540), ("SkyAirCumulus", 1000),
            ("SkyAirCumuliFar", 1200), ("SkyAirCirrus", 1040), ("CeilingLarge", 2572), ("StormLarge", 2572),
            ("BrokenLarge", 2572), ("SkyAirCeiling", 2060), ("SkyAirStorm", 2060), ("SkyAirBroken", 2060),
        ]
        for room in Self.rooms {
            for drift in WideAir(look.weather, in: room, isDark: look.isDark).sky.clouds {
                guard let known = widths.first(where: { drift.picture.name.contains($0.name) }) else { continue }
                #expect(drift.frame.width * room.scale <= known.pixels + 1, "\(drift.id) \(room.size)")
            }
        }
    }

    /// A window that is drawn larger moves its clouds, and has nothing painted.
    @Test(arguments: SkyRoomTests.Look.all)
    func aWindowThatGrowsNeedsNoNewPicture(look: SkyRoomTests.Look) {
        func pictures(_ width: CGFloat) -> [String] {
            let room = Self.room(CGSize(width: width, height: 800), list: false)
            let air = WideAir(look.weather, in: room, isDark: look.isDark)
            return air.veils(small: [], number: .zero, gone: []).flatMap(\.drifts).map(\.picture.name)
        }
        let first = pictures(900)
        #expect(stride(from: 901, to: 2560, by: 83).allSatisfy { pictures($0) == first })
    }

    @Test(arguments: [-1, -0.5, 0, 0.4, 1], [4.0, 20, 60])
    func theSunStandsClearOfWordsAndNumber(side: Double, height: Double) throws {
        let weather = SkyWeather(cloud: 0.45, sunHeight: height, sunSide: side)
        for room in Self.rooms where room.size.width > 800 {
            let clouds = WideAir(weather, in: room, isDark: false).sky.clouds
            let sun = try #require(clouds.first { $0.id == "sun" }).frame
            let disc = CGRect(x: sun.midX - 24, y: sun.midY - 24, width: 48, height: 48)
            #expect(!disc.intersects(room.number) && !disc.intersects(room.words), "\(room)")
            #expect(disc.midX > 0 && disc.midX < room.size.width && disc.maxY < room.rim)
        }
    }

    /// The number's own cloud is on its other side. Wind and hour know no language.
    @Test func whatIsMirroredIsThePageAndNotTheWorld() throws {
        let weather = SkyWeather(cloud: 0.45, wind: 0.5, sunHeight: 30, sunSide: 0.6)
        let size = CGSize(width: 1440, height: 900)
        let rooms = [false, true].map { Self.room(size, list: false, isMirrored: $0) }
        let skies = rooms.map { WideAir(weather, in: $0, isDark: false).sky.clouds }
        #expect(skies[0].map(\.speed) == skies[1].map(\.speed))
        let great = try skies.map { try #require($0.first { $0.id == "great" }).frame.midX }
        #expect(great[0] < rooms[0].number.minX && great[1] > rooms[1].number.maxX)
        for (room, sky) in zip(rooms, skies) {
            // Afternoon: the right one of the two gaps.
            let sun = try #require(sky.first { $0.id == "sun" }).frame.midX
            #expect(sun > min(room.number.midX, room.words.midX))
        }
    }

    @Test func aWideSkyHasMoreCloudsAndNotLargerOnes() {
        let weather = SkyWeather(cloud: 0.45, wind: 0.2, sunHeight: 30)
        func seen(_ width: CGFloat) -> [SkyDrift] {
            let room = Self.room(CGSize(width: width, height: 800), list: false)
            return WideAir(weather, in: room, isDark: false).sky.clouds.filter {
                $0.id != "sun" && $0.id != "veil" && $0.frame.minX < width && $0.frame.maxX > 0
            }
        }
        #expect(seen(2000).count > seen(800).count)
        #expect(seen(2000).map(\.frame.height).max() == seen(800).map(\.frame.height).max())
    }

    /// Behind the list there are only the colours of the cover, which is what the page has above it.
    @Test func whereTheCloudsEndTheCoverGoesOnInItsColours() throws {
        let weather = SkyWeather(backdrop: .rain, cloud: 1, fall: .rain, strength: 0.6)
        let stage = WideStage(size: CGSize(width: 1200, height: 800), hasPlacesOpen: true, isMac: true, bar: 0)
        let cover = try #require(WideColors.cover(weather, isDark: false))
        let colors = WideColors(
            fields: cover.fields, light: WideLight(stage, isMirrored: false), cover: cover)
        let aside = try #require(colors.aside)
        #expect(aside.width > 288 && aside.minY > 0 && aside.maxY == 800)
        let place = colors.light.place(x: 100, y: 700)
        #expect(colors.light(x: 100, y: 700) == SkyField.light(of: cover.fields, x: place.x, y: place.y)
            .covered(by: cover.light(down: min(1, place.y) * 0.75), 1))
        // Far from the list the open sky, before which the clouds are.
        let far = colors.light.place(x: 900, y: 100)
        #expect(colors.light(x: 900, y: 100) == SkyField.light(of: cover.fields, x: far.x, y: far.y))
        #expect(WideColors.cover(SkyWeather(cloud: 0.45), isDark: false) == nil)
    }
}
