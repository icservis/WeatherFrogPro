import Testing
@testable import WeatherFrogKit

@Suite struct TemperatureScaleTests {
    private func close(_ first: LinearColor, _ second: LinearColor) -> Bool {
        abs(first.red - second.red) < 1e-9 && abs(first.green - second.green) < 1e-9
            && abs(first.blue - second.blue) < 1e-9
    }

    @Test(arguments: [
        (-28.0, UInt32(0x6a5be0)), (-16, 0x4a7ff0), (-4, 0x37a7ee), (6, 0x1fb7b4), (14, 0x3dbb58),
        (21, 0xb6cb1f), (26, 0xffbd0a), (32, 0xff8a12), (38, 0xf4512c), (44, 0xd11f4b),
        (-60, 0x6a5be0), (90, 0xd11f4b),
    ])
    func stops(celsius: Double, hex: UInt32) {
        #expect(close(TemperatureScale.color(celsius: celsius), LinearColor(sRGB: hex)))
    }

    @Test func mixedInLinearLight() {
        let low = LinearColor(sRGB: 0x1fb7b4)
        let high = LinearColor(sRGB: 0x3dbb58)
        let middle = LinearColor(
            red: (low.red + high.red) / 2, green: (low.green + high.green) / 2, blue: (low.blue + high.blue) / 2)
        #expect(close(TemperatureScale.color(celsius: 10), middle))
    }

    @Test func linearValuesOfTheEnds() {
        #expect(close(LinearColor(sRGB: 0xffffff), LinearColor(red: 1, green: 1, blue: 1)))
        #expect(close(LinearColor(sRGB: 0x000000), LinearColor(red: 0, green: 0, blue: 0)))
        #expect(abs(LinearColor(sRGB: 0x808080).red - 0.2158605) < 1e-6)
    }

    @Test func notANumberDoesNotCrash() {
        #expect(close(TemperatureScale.color(celsius: .nan), LinearColor(sRGB: 0x6a5be0)))
    }
}
