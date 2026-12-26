import Testing

struct WindowOrderTests {
    private final class Model {}

    private let first = Model(), second = Model()

    @Test func theWindowLastInFrontCounts() {
        var order = WindowOrder<Model>()
        order.show(first, isActive: true)
        order.show(second, isActive: true)
        #expect(order.front === second)
        order.show(first, isActive: true)
        #expect(order.front === first)
    }

    /// Such as when the settings window comes to the front.
    @Test func aWindowThatOnlyLosesTheFrontStillCounts() {
        var order = WindowOrder<Model>()
        order.show(first, isActive: true)
        order.show(second, isActive: true)
        order.show(second, isActive: false)
        #expect(order.front === second)
    }

    @Test func aWindowThatOpensBehindCountsOnlyWhenItIsAlone() {
        var order = WindowOrder<Model>()
        order.show(first, isActive: false)
        #expect(order.front === first)
        order.show(second, isActive: false)
        #expect(order.front === first)
    }

    @Test func aClosedWindowGivesWayToTheOneBehindIt() {
        var order = WindowOrder<Model>()
        order.show(first, isActive: true)
        order.show(second, isActive: true)
        order.close(second)
        #expect(order.front === first)
    }

    @Test func theLastWindowLeavesItsWeatherUntilAnotherOpens() {
        var order = WindowOrder<Model>()
        order.show(first, isActive: true)
        order.close(first)
        #expect(order.front === first)
        order.show(second, isActive: false)
        #expect(order.front === second)
    }
}
