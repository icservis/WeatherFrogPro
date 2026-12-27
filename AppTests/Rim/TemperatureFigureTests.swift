import CoreGraphics
import Foundation
import SwiftUI
import Synchronization
import Testing
import WeatherFrogKit

struct TemperatureFigureTests {
    /// Beside the digits stand high and low, 62 pt wide with two digits, and 6 pt of air.
    private static let beside: CGFloat = 68

    private func figure(_ text: String?, screen: CGFloat, beside: CGFloat = beside) -> TemperatureFigure {
        let stage = Stage(size: CGSize(width: screen, height: 874), safeTop: 62)
        return .fitting(text, height: stage.figureRoom, line: stage.line, beside: beside)
    }

    @Test(arguments: [320, 360, 375, 390, 393, 402, 420, 440], [0, 68, 84])
    func usualTemperaturesShareOneHeight(_ screen: CGFloat, beside: CGFloat) {
        let figures = (0...39).map { figure("\($0)°", screen: screen, beside: beside) }
        let line = screen - 32
        for figure in figures {
            #expect(abs(figure.height - figures[0].height) < 0.001)
            #expect(figure.width <= line + 0.001 && figure.digits + beside <= line + 0.001)
        }
        if screen >= 402, beside <= 68 { #expect(figures[0].height == 188) }
    }

    @Test(arguments: ["−23°", "104°", "−40°"])
    func longOnesFitTheNarrowestScreen(_ text: String) {
        let figure = figure(text, screen: 320)
        #expect(figure.width <= 320 - 32)
        #expect(figure.digits + Self.beside <= 320 - 32 + 0.001)
        #expect(figure.height > 80)
        let ink = figure.outline.boundingRect.union(figure.ring.boundingRect)
        #expect(abs(ink.minX) < 0.001)
        #expect(abs(ink.width - figure.width) < 0.001)
    }

    @Test(arguments: 0...9)
    func theRingStandsClearOfTheLastDigit(_ digit: Int) {
        let figure = TemperatureFigure("1\(digit)°", height: 188)
        #expect(figure.degree.minX - figure.digits >= 4)
        #expect(abs(figure.degree.maxX - figure.width) < 0.001)
        #expect(figure.degree.minY == 0)
        let ink = figure.ring.boundingRect
        #expect(abs(ink.minX - figure.degree.minX) < 0.01 && abs(ink.maxY - figure.degree.maxY) < 0.01)
    }

    /// Hyphen or minus sign, whatever the locale writes.
    @Test func bothMinusSignsLookTheSame() {
        let minus = TemperatureFigure("\u{2212}14°", height: 188)
        #expect(TemperatureFigure("-14°", height: 188) == minus)
        #expect(minus.width > TemperatureFigure("14°", height: 188).width)
    }

    @Test(arguments: [-40, -5, 0, 9, 21, 40.0])
    func theTextOfWeatherFormatIsUnderstood(_ celsius: Double) {
        for choice in [TemperatureChoice.celsius, .fahrenheit] {
            for locale in ["en_US", "cs_CZ"] {
                let format = WeatherFormat(
                    choices: UnitChoices(temperature: choice), locale: Locale(identifier: locale))
                let degrees = Int(choice == .celsius ? celsius : (celsius * 1.8 + 32).rounded())
                #expect(
                    TemperatureFigure(format.temperature(celsius), height: 188)
                        == TemperatureFigure("\(degrees)", height: 188))
            }
        }
    }

    /// A font that two threads make and let go at the same moment now and then does not come.
    @Test func allAreRoundedWhenMadeSideBySide() {
        let heights: [CGFloat] = [100, 107]
        // Fonts that wait in a pool would stay all the while, and nothing would be made anew.
        let figures = autoreleasepool { heights.map { TemperatureFigure("2", height: $0) } }
        let others = Mutex(0)
        DispatchQueue.concurrentPerform(iterations: 2) { thread in
            for round in 0..<2000 {
                autoreleasepool {
                    let index = (thread + round) % 2
                    if TemperatureFigure("2", height: heights[index]) != figures[index] { others.withLock { $0 += 1 } }
                }
            }
        }
        #expect(others.withLock { $0 } == 0)
    }

    @Test func aMissingTemperatureIsADashAsThickAsTheDigits() {
        let dash = TemperatureFigure(nil, height: 188)
        #expect(dash.degree.isEmpty)
        #expect(dash.width == dash.digits)
        // The foot of the 2 is the same kind of stroke.
        let two = TemperatureFigure("2", height: 188)
        let stroke = (150..<188).count { two.outline.contains(CGPoint(x: two.digits / 2, y: CGFloat($0) + 0.5)) }
        #expect(abs(dash.outline.boundingRect.height - CGFloat(stroke)) < 3)
        #expect(TemperatureFigure("", height: 188) == dash)
    }

    @Test func theDockedNumberEndsAtTwiceItsSize() {
        for text in ["21°", "−14°", "104°", nil] {
            let figures = TemperatureFigures(text, height: 188, line: 288, beside: 68)
            #expect(abs(figures.docked.height - 42) < 0.001)
        }
    }

    @MainActor @Test func theCacheFollowsTextAndSize() {
        var built = 0
        let cache = TemperatureFigureCache {
            built += 1
            return TemperatureFigures($0, height: $1, line: $2, beside: $3)
        }
        let first = cache.figures("21°", height: 188, line: 370, beside: 68)
        #expect(cache.figures("21°", height: 188, line: 370, beside: 68) == first)
        #expect(built == 1)
        #expect(cache.figures("22°", height: 188, line: 370, beside: 68) != first)
        #expect(cache.figures("21°", height: 132, line: 370, beside: 68).big.height == 132)
        #expect(built == 3)
    }

    /// The foot of the 2 lies at its left, whichever way the language runs.
    @MainActor @Test(arguments: [LayoutDirection.leftToRight, .rightToLeft])
    func theNumberIsNeverMirrored(_ direction: LayoutDirection) throws {
        let figure = TemperatureFigure("21°", height: 188)
        let view = TemperatureFigureView(
            figure: figure, palette: Palette(.sun, isDark: false),
            stage: Stage(size: CGSize(width: 402, height: 874), safeTop: 62))
        let image = try #require(ImageRenderer(content: view.environment(\.layoutDirection, direction)).cgImage)
        let picture = NSBitmapImageRep(cgImage: image)
        func isInk(_ x: CGFloat, _ y: CGFloat) throws -> Bool {
            let scale = CGFloat(picture.pixelsWide) / figure.width
            return try #require(picture.colorAt(x: Int(x * scale), y: Int(y * scale))).alphaComponent > 0.9
        }
        for x in stride(from: CGFloat(4), to: figure.digits, by: 4) {
            #expect(try isInk(x, 180) == figure.outline.contains(CGPoint(x: x, y: 180)))
        }
        // The ring is a ring, at the right end.
        #expect(try isInk(figure.degree.midX, 3))
        #expect(try !isInk(figure.degree.midX, figure.degree.midY))
    }
}
