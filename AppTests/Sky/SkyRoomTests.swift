import Foundation
import Testing
import WeatherFrogKit

/// Skies are composed for a room, not for a page.
@Suite struct SkyRoomTests {
    struct Look: Sendable, CustomTestStringConvertible {
        let name: String
        let weather: SkyWeather
        var isDark = false

        var testDescription: String { "\(name), \(isDark ? "dark" : "light")" }

        private static func made(
            _ name: String, _ backdrop: Backdrop, cloud: Double, fall: SkyWeather.Fall = .none, strength: Double = 0,
            fog: Double = 0, storm: Bool = false, sun: Double = 40
        ) -> (String, SkyWeather) {
            (name, SkyWeather(
                backdrop: backdrop, cloud: cloud, fall: fall, strength: strength, fog: fog, hasLightning: storm,
                wind: 0.3, sunHeight: sun, sunSide: 0.4))
        }

        static let all = [
            made("clear", .sun, cloud: 0), made("partly", .sun, cloud: 0.45), made("mostly", .cloud, cloud: 0.8),
            made("cloudy", .cloud, cloud: 1), made("heat", .heat, cloud: 0.1), made("fog", .cloud, cloud: 0, fog: 0.9),
            made("drizzle", .rain, cloud: 0.9, fall: .rain, strength: 0.2),
            made("rain", .rain, cloud: 0.95, fall: .rain, strength: 0.6),
            made("storm", .rain, cloud: 1, fall: .rain, strength: 0.8, storm: true),
            made("snow", .frost, cloud: 0.95, fall: .snow, strength: 0.5), made("frost", .frost, cloud: 0),
            made("night", .night, cloud: 0, sun: -30), made("partly night", .night, cloud: 0.45, sun: -30),
        ].flatMap { [Look(name: $0.0, weather: $0.1), Look(name: $0.0, weather: $0.1, isDark: true)] }
    }

    private static let phone = SkyRoom(
        size: CGSize(width: 402, height: 460), rim: 400, number: CGRect(x: 24, y: 240, width: 170, height: 118),
        quiet: [CGRect(x: 24, y: 70, width: 210, height: 80), CGRect(x: 206, y: 250, width: 60, height: 80)])

    /// The rooms that are asked for: a phone's, one that runs from the right, a wide one with a place for its clouds
    /// and one without a word in it.
    private static let rooms = [
        phone, phone.mirrored,
        SkyRoom(
            size: CGSize(width: 1180, height: 640), rim: 560, number: CGRect(x: 60, y: 300, width: 300, height: 200),
            free: 520...1120),
        SkyRoom(size: CGSize(width: 340, height: 90), rim: 90),
    ]

    @Test(arguments: Look.all)
    func everythingHasItsPlaceInEveryRoom(look: Look) {
        for room in Self.rooms {
            let sky = AirSky(look.weather, in: room, isDark: look.isDark)
            let veils = sky.veils(in: room)
            let drifts = veils.flatMap(\.drifts) + sky.before
            #expect(!sky.fields.isEmpty)
            for veil in veils { #expect(Set(veil.drifts.map(\.id)).count == veil.drifts.count, "\(veil.id)") }
            for drift in drifts {
                #expect(drift.frame.width > 0 && drift.frame.height > 0, "\(drift.id) \(room)")
                #expect(drift.frame.minX.isFinite && drift.frame.minY.isFinite)
                #expect(drift.speed.dx.isFinite && drift.speed.dy.isFinite)
            }
        }
    }

    /// The strip of a page that flies in has more sky at its sides, and nothing in it is elsewhere for that.
    @Test(arguments: Look.all)
    func aWiderSkyHasEverythingInItsPlace(look: Look) {
        let room = Self.phone, margin: CGFloat = 60
        let sky = AirSky(look.weather, in: room, isDark: look.isDark)
        let wide = sky.widened(by: margin, in: room.size.width)
        #expect(sky.clouds.map(\.id) == wide.clouds.map(\.id))
        for (one, other) in zip(sky.clouds, wide.clouds) {
            #expect(abs(one.frame.midX + margin - other.frame.midX) < 0.001, "\(one.id)")
        }
        for x in [0.0, 0.3, 0.8, 1] {
            let there = (x * room.size.width + margin) / (room.size.width + 2 * margin)
            let one = SkyField.light(of: sky.fields, x: x, y: 0.4)
            let other = SkyField.light(of: wide.fields, x: there, y: 0.4)
            #expect(abs(one.red - other.red) < 0.001 && abs(one.blue - other.blue) < 0.001)
        }
    }

    /// Sun and wind stand where they are for every language, only the free room is on the other side.
    @Test func whatIsMirroredIsTheRoomAndNotTheWorld() {
        let weather = SkyWeather(cloud: 0.45, wind: 0.5, sunHeight: 30, sunSide: -0.6)
        let room = Self.phone
        let sky = AirSky(weather, in: room, isDark: false)
        let other = AirSky(weather, in: room.mirrored, isDark: false)
        #expect(sky.clouds.map(\.id) == other.clouds.map(\.id))
        for (one, two) in zip(sky.clouds, other.clouds) {
            #expect(one.speed.dx * two.speed.dx >= 0, "\(one.id) goes against the wind")
        }
        let middle = room.size.width / 2
        if let great = sky.clouds.first(where: { $0.id == "great" }),
           let mirrored = other.clouds.first(where: { $0.id == "great" }) {
            #expect(great.frame.midX > middle && mirrored.frame.midX < middle)
        } else {
            Issue.record("The great cloud is gone")
        }
        #expect(sky.thin.map { $0.mirrored(in: room.size.width).minY } == other.thin.map(\.minY))
    }

    @Test func seenTwiceInAMirrorARoomIsItself() {
        for room in Self.rooms { #expect(room.mirrored.mirrored == room) }
        #expect(SkyRoom(size: CGSize(width: 100, height: 50), rim: 40).mirrored.number.isEmpty)
    }

    /// Beside a camera at the side the sky reaches farther than the page, and its places are counted from its own edge.
    @Test func theRoomOfAPageThatIsInset() {
        let stage = Stage(
            size: CGSize(width: 402, height: 700), safeTop: 62, sides: PageSides(leading: 44, trailing: 20), header: 82)
        let number = TemperatureFigure("21", height: 120)
        let left = SkyRoom(stage, number: number, isMirrored: false)
        let right = SkyRoom(stage, number: number, isMirrored: true)
        #expect(left.number.minX == 44 + Stage.margin)
        #expect(right.size.width - right.number.maxX == 44 + Stage.margin)
        #expect(left.number.maxY == stage.rim - stage.foot && left.number.minY == right.number.minY)
    }

    /// For those who asked for more contrast nothing falls through a word, and clouds are thinner there.
    @Test(arguments: Look.all)
    func withMoreContrastItIsCalmerBesideWords(look: Look) {
        let sky = AirSky(look.weather, in: Self.phone, isDark: look.isDark)
        let usual = sky.veils(in: Self.phone), calm = sky.veils(in: Self.phone, isCalm: true)
        func ids(_ veils: [SkyVeil]) -> [String] { veils.filter { $0.id != "silver" }.flatMap(\.drifts).map(\.id) }
        #expect(ids(usual) == ids(calm))
        for veil in calm {
            #expect(veil.quiet.contains(Self.phone.number) && Self.phone.quiet.allSatisfy(veil.quiet.contains))
            #expect(veil.calm <= (veil.id == "clouds" ? 0.5 : 0))
        }
    }

    // MARK: On a page

    /// The clouds keep their places while the page is scrolled, and end nowhere over the sheet when it is pulled down.
    @Test func theCloudsReachTheSheetHoweverItStands() {
        var stage = Stage(size: CGSize(width: 402, height: 874), safeTop: 62)
        let size = stage.sky
        let still = Motion(stage: stage)
        for scrolled in [0, 40, 900] as [CGFloat] { #expect(still.air(size, scrolled) == Pose()) }
        for (lowered, pulled) in [(0, 150), (160, 0), (160, 80)] as [(CGFloat, CGFloat)] {
            stage.lowered = lowered
            let motion = Motion(stage: stage), pose = motion.air(size, -pulled)
            #expect(pose.scaleX == pose.scaleY && pose.scaleY > 1)
            #expect(abs(size.height * pose.scaleY - motion.rim(-pulled) - 60) < 0.01)
            #expect(abs(pose.x + size.width * pose.scaleX / 2 - size.width / 2) < 0.01)
        }
    }

    @Test func wordsAreQuietWhereTheyStand() {
        let stage = Stage(size: CGSize(width: 402, height: 874), safeTop: 62)
        let number = TemperatureFigure("21", height: stage.figureRoom)
        let words = TodayWordSizes(
            title: CGSize(width: 90, height: 26), saying: CGSize(width: 260, height: 50),
            reach: CGSize(width: 62, height: 56))
        let left = stage.quiet(words, beside: number, isMirrored: false)
        let right = stage.quiet(words, beside: number, isMirrored: true)
        #expect(left.count == 5 && right.count == 5)
        #expect(left[2].minX == Stage.margin && right[2].maxX == 402 - Stage.margin)
        // High and low stand beside the number, on its far side.
        #expect(left[4].minX > 200 && right[4].maxX < 402 - Stage.margin - number.width)
        #expect(stage.quiet(TodayWordSizes(title: .zero), beside: number, isMirrored: false).count == 3)
    }

    // MARK: The light agrees with the words

    /// Words are dark by day and in heat, and white under everything else: a sky that thinks otherwise hides them.
    @Test func theMoodHasTheWordsOfThePage() {
        for backdrop in Backdrop.allCases {
            for isDark in [false, true] {
                for fall in [SkyWeather.Fall.none, .rain, .snow] where (fall == .none) || Self.isWet(backdrop) {
                    let sun = backdrop == .night ? -20.0 : 20
                    let weather = SkyWeather(
                        backdrop: backdrop, cloud: 0.9, fall: fall, strength: 0.4, sunHeight: sun)
                    let mood = AirMood(weather, isDark: isDark)
                    let hasBrightWords = Palette(backdrop, isDark: isDark).words.green > 0.4
                    let isDarkSky = mood != .day && mood != .heat && mood != .dimHeat
                    #expect(hasBrightWords == isDarkSky, "\(backdrop) \(isDark) \(fall) \(mood)")
                }
            }
        }
    }

    /// The sun rises before its middle does. While it is there no sky has the clouds or the stars of a night.
    @Test(arguments: [SunHeight.horizon, -0.5, -0.01, 0])
    func aLowSunIsStillDay(height: Double) {
        for cloud in [0, 0.2, 0.45, 0.8, 1] {
            let day = SkyWeather(backdrop: cloud < 0.65 ? .sun : .cloud, cloud: cloud, sunHeight: height)
            for isDark in [false, true] {
                #expect(AirMood(day, isDark: isDark) != .night)
                #expect(AirSky(day, in: Self.phone, isDark: isDark).stars.isEmpty)
            }
            var night = day
            (night.backdrop, night.sunHeight) = (.night, SunHeight.horizon.nextDown)
            #expect(AirMood(night, isDark: false) == .night)
        }
        #expect(SmallSky.slit(SkyWeather(sunHeight: height), rim: 400) == SmallSky.slit(SkyWeather(), rim: 400))
    }

    /// Where a closed cover is thinner, more of its own colour is seen, and no light of a town comes through fog.
    @Test(arguments: [false, true])
    func behindAClosedSkyIsNoOther(isDark: Bool) {
        for fall in [SkyWeather.Fall.none, .rain, .sleet, .snow] {
            let weather = SkyWeather(
                backdrop: fall == .none ? .cloud : fall == .rain ? .rain : .frost, cloud: 1, fall: fall,
                strength: fall == .none ? 0 : 0.8, hasLightning: fall == .rain)
            let tones = SkyTones(weather, isDark: isDark)
            for down in stride(from: 0, through: 1, by: 0.1) {
                let ground = SkyField.light(of: tones.fields, x: 0.3, y: down)
                #expect(contrast(ground, tones.light(down: down)) < 1.12, "\(fall) at \(down)")
            }
        }
        let fog = AirSky(SkyWeather(backdrop: .night, fog: 0.8, sunHeight: -30), in: Self.phone, isDark: isDark)
        for x in [0.0, 0.5, 1] {
            let light = SkyField.light(of: fog.fields, x: x, y: 1)
            #expect(light.red < light.blue * 1.1)
        }
    }

    private static func isWet(_ backdrop: Backdrop) -> Bool { [.rain, .frost, .night].contains(backdrop) }

    // MARK: Tones

    /// What stands alone for a sky holds its words as the sky does. Over the land it is paler, for the number alone.
    @Test(arguments: Look.all)
    func wordsStandOutFromTheTones(look: Look) {
        let tones = SkyTones(look.weather, isDark: look.isDark)
        let words = Palette(look.weather.backdrop, isDark: look.isDark).words
        #expect(tones.stops.count > 2)
        for down in stride(from: 0, through: 1, by: 0.05) {
            let ratio = contrast(tones.light(down: down), words)
            #expect(ratio >= (down < 0.75 ? 4.5 : 3), "\(ratio) at \(down)")
        }
        #expect(tones.light(down: -1) == tones.light(down: 0) && tones.light(down: 2) == tones.light(down: 1))
    }

    private func contrast(_ one: LinearColor, _ other: LinearColor) -> Double {
        let lights = [one, other].map { 0.2126 * $0.red + 0.7152 * $0.green + 0.0722 * $0.blue }.sorted()
        return (lights[1] + 0.05) / (lights[0] + 0.05)
    }

    /// Beside a sheet, in the camera's column of a closed iPhone Duo, the sky can be seen down to the foot.
    @Test(arguments: [false, true])
    func cloudsSinkIntoTheAirOverTheLandBesideASheet(isMirrored: Bool) throws {
        var room = SkyRoom(size: CGSize(width: 466, height: 678), rim: 355, isMirrored: isMirrored)
        let weather = SkyWeather(backdrop: .cloud, cloud: 1)
        #expect(!AirSky(weather, in: room, isDark: false).clouds.contains { $0.id == "land" })
        room.goesOnBelow = true
        let land = try #require(AirSky(weather, in: room, isDark: false).clouds.last)
        #expect(land.id == "land" && land.speed == .zero && land.opacity == 1)
        #expect(land.frame.minX == 0 && land.frame.maxX == 466 && land.frame.maxY == 678)
        #expect(land.frame.minY < room.rim)
    }

    @Test func everyCoverHasItsRows() {
        for kind in [AirRoof.Kind.broken, .cloudy, .heavy] { #expect(AirRows.all[kind.rawValue]?.rows.count == 8) }
        for (name, rows) in AirRows.all {
            #expect(rows.rows.count == 8 && rows.rows.allSatisfy { $0.count == 4 }, "\(name)")
            #expect(rows.rows.joined().allSatisfy { (0...1000).contains($0) })
        }
    }

    // MARK: Stills

    /// Without the pictures of the catalogue, which the tests do not have, colours and rain are there all the same.
    @Test func aStillFillsItsFrameAndStandsUpright() throws {
        let weather = SkyWeather(backdrop: .night, sunHeight: -30)
        let room = SkyRoom(size: CGSize(width: 120, height: 60), rim: 60)
        let picture = SkyPicture.sky(weather, in: room, isDark: false, scale: 2)
        let image = try #require(picture.paint())
        #expect(image.width == 240 && image.height == 120)
        let bytes = try #require(image.dataProvider?.data as Data?)
        func pixel(_ x: Int, _ y: Int) -> [Int] {
            (0..<4).map { Int(bytes[y * image.bytesPerRow + x * 4 + $0]) }
        }
        let sky = AirSky(weather, in: room, isDark: false)
        func distance(_ y: Int, to down: Double) -> Double {
            let light = SkyField.light(of: sky.fields, x: 0.02, y: down)
            let wanted = [light.blue, light.green, light.red].map { LinearColor.screen($0) * 255 }
            return zip(pixel(4, y), wanted).map { abs(Double($0) - $1) }.max() ?? 255
        }
        // The glow over the land lies at the foot. Stars and the milky way take little away from it.
        #expect(distance(4, to: 0.04) < 30 && distance(4, to: 0.96) > 60)
        #expect(distance(115, to: 0.96) < 30 && distance(115, to: 0.04) > 60)
        #expect(pixel(0, 0)[3] == 255 && pixel(239, 119)[3] == 255)
    }

    @Test func anotherSkyIsAnotherPicture() {
        let room = SkyRoom(size: CGSize(width: 120, height: 60), rim: 60)
        func name(_ weather: SkyWeather, _ room: SkyRoom, isDark: Bool = false) -> String {
            SkyPicture.sky(weather, in: room, isDark: isDark, scale: 2).name
        }
        let one = name(SkyWeather(), room)
        #expect(one == name(SkyWeather(), room))
        #expect(one != name(SkyWeather(cloud: 0.5), room))
        #expect(one != name(SkyWeather(), room, isDark: true))
        #expect(one != name(SkyWeather(), SkyRoom(size: CGSize(width: 121, height: 60), rim: 60)))
    }
}
