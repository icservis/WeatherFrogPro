import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct WetSpellTests {
    private let start: Date

    init() throws {
        start = try TestZone("Europe/Prague").at(6, 10, 9)
    }

    private func hour(
        _ index: Int, amount: Double, chance: Double = 0.5, snowfall: Double = 0, kind: PrecipitationKind = .rain
    ) -> HourForecast {
        madeHour(
            start.addingTimeInterval(Double(index) * 3600), kind: kind, chance: chance, amount: amount,
            snowfall: snowfall)
    }

    @Test func dryAndMissingHoursEndARun() {
        let spells = WetSpell.spells(in: [
            hour(6, amount: 2), hour(0, amount: 0.05, chance: 0.2, snowfall: 1),
            hour(1, amount: 1, chance: 0.9, snowfall: 2, kind: .snow), hour(2, amount: 0), hour(3, amount: 1),
            hour(5, amount: 1), hour(0, amount: 50),
        ])
        #expect(spells.map(\.start) == [0, 3, 5].map { start.addingTimeInterval($0 * 3600) })
        #expect(spells.map(\.end) == [2, 4, 7].map { start.addingTimeInterval($0 * 3600) })
        #expect(spells.map(\.amount) == [1.05, 1, 3])
        #expect(spells.map(\.snowfall) == [3, 0, 0])
        #expect(spells.map(\.chance) == [0.9, 0.5, 0.5])
        #expect(spells.map(\.kind) == [.mixed, .rain, .rain])
    }

    @Test func nothingWet() {
        #expect(WetSpell.spells(in: []).isEmpty)
        #expect(WetSpell.spells(in: [hour(0, amount: 0)]).isEmpty)
    }
}
