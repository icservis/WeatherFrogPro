import CoreGraphics
import Foundation
import WeatherFrogKit

/// The colours along the line: the temperature's own, and where it changes some more of where it is going, so that an
/// even day has its warmer and its colder side as well.
struct LineColors: Sendable {
    let layout: GraphLayout
    /// How many hours ahead a change is seen.
    private static let ahead = 1.8

    func celsius(_ slot: Double) -> Double {
        let (line, stage) = (layout.line, layout.stage)
        func at(_ slot: Double) -> Double { layout.celsius(at: line.y(at: stage.x(slot))) }
        return at(slot) + (at(slot + 0.5) - at(slot - 0.5)) * Self.ahead
    }

    func color(_ slot: Double) -> LinearColor { TemperatureScale.color(celsius: celsius(slot)) }
}

extension LinearColor {
    static let white = LinearColor(red: 1, green: 1, blue: 1)
    static let black = LinearColor(red: 0, green: 0, blue: 0)

    /// As deep as it has to be to stand out three to one from a light paper that has half of the same colour on it, and
    /// no deeper.
    func deepened(on paper: LinearColor) -> LinearColor {
        let most = (paper.covered(by: self, 0.52).luminance + 0.05) / 3.05 - 0.05
        return luminance > most ? mixed(.black, 1 - most / luminance) : self
    }
}

extension HourSky {
    /// The light behind the hills at an hour, and how strong it is: gold by day, embers when the sun is low, the moon's
    /// at night.
    func rim(_ slot: Double) -> (color: LinearColor, share: Double) {
        let (sun, grey) = (sun(slot), backdrop == .cloud ? 0.8 : grey(slot))
        let day = min(max((sun + 0.25) / 0.5, 0), 1)
        let low = exp(-pow((sun - 0.02) / 0.2, 2)) * (1 - 0.6 * grey)
        let light = LinearColor(hex: 0xa9bbff).mixed(LinearColor(hex: 0xfff0c4), day)
            .mixed(LinearColor(hex: 0xe9f1f7), grey * day).mixed(LinearColor(hex: 0xffb36b), low)
        return (light, 0.42 + 0.4 * day * (1 - 0.3 * grey) + 0.2 * low)
    }
}
