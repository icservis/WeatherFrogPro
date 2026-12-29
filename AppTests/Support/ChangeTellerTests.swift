import Testing

@MainActor
struct ChangeTellerTests {
    private final class Told { var pairs: [[Int?]] = [] }

    private let teller = ChangeTeller<Int>(), told = Told()

    private func hear(_ values: Int...) {
        for value in values { teller.hear(value) { [told] in told.pairs.append([$0, $1]) } }
    }

    private func frameEnds() async { for _ in 0..<5 { await Task.yield() } }

    @Test func ofManyChangesInAFrameTheLastIsTold() async {
        hear(1, 2, 3, 4)
        #expect(told.pairs.isEmpty)
        await frameEnds()
        #expect(told.pairs == [[nil, 4]])
        hear(5, 6)
        await frameEnds()
        #expect(told.pairs == [[nil, 4], [4, 6]])
    }

    @Test func whatIsTheSameInTheEndIsNotTold() async {
        hear(1)
        await frameEnds()
        hear(1)
        hear(2, 1)
        await frameEnds()
        #expect(told.pairs == [[nil, 1]])
    }

    /// The first one may stem from a view that knows less.
    @Test func theLastActionIsTheOneThatIsCalled() async {
        var names: [String] = []
        teller.hear(1) { _, _ in names.append("first") }
        teller.hear(1) { _, _ in names.append("last") }
        await frameEnds()
        #expect(names == ["last"])
    }
}
