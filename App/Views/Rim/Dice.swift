/// Scattered numbers from 0 to 1, the same at every start.
struct Dice {
    private var state: Int

    init(_ seed: Int) { state = seed }

    mutating func next() -> Double {
        state = state * 16807 % 2_147_483_647
        return Double(state) / 2_147_483_647
    }
}
