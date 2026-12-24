import Foundation

/// The chance and amount of rain or snow, left out where they would say nothing.
struct RainText {
    /// From here on a chance is worth naming.
    static let smallestChance = 0.095

    let chance: String?
    let amount: String?

    init(chance: Double, amount: Double) {
        self.chance = chance >= Self.smallestChance ? WeatherText.percent(chance) : nil
        // Less than a tenth of a millimetre would read as "0".
        self.amount = amount >= 0.05 ? WeatherText.rainAmount(amount) : nil
    }

    var isDry: Bool { chance == nil && amount == nil }
}
