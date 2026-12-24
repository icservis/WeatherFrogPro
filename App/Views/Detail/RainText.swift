import WeatherFrogKit

/// The chance and amount of rain or snow, left out where they would say nothing.
struct RainText {
    /// From here on a chance is worth naming.
    static let smallestChance = 0.095

    let chance: String?
    let amount: String?

    init(chance: Double, amount: Double, format: WeatherFormat) {
        self.chance = chance >= Self.smallestChance ? format.percent(chance) : nil
        // What would read as zero is left out.
        self.amount = format.showsRain(amount) ? format.rainAmount(amount) : nil
    }

    var isDry: Bool { chance == nil && amount == nil }
}
