import Testing

struct RoadAimTests {
    @Test func aMapThatShowsTheRoadIsLeftAlone() {
        var aim = RoadAim()
        #expect(aim.answer(isRight: true, byPerson: false) == .right)
        #expect(aim.asks == 0)
    }

    @Test func aMapThatTookAnotherScaleIsAskedAgain() {
        var aim = RoadAim()
        #expect(aim.answer(isRight: false, byPerson: false) == .again)
        #expect(aim.answer(isRight: true, byPerson: false) == .right)
        // It starts anew after it was right.
        for _ in 1...RoadAim.mostAsks { #expect(aim.answer(isRight: false, byPerson: false) == .again) }
        #expect(aim.answer(isRight: false, byPerson: false) == .taken)
    }

    /// The map had been on its way all the time. Once it had arrived, it was sent back to where it was given up.
    @Test func aMapThatWasGivenUpIsNotCalledBack() {
        var aim = RoadAim()
        for _ in 1...RoadAim.mostAsks { _ = aim.answer(isRight: false, byPerson: false) }
        #expect(aim.answer(isRight: false, byPerson: false) == .taken)
        #expect(aim.answer(isRight: false, byPerson: false) == .taken)
    }

    @Test func wherePeopleMoveItItStays() {
        var aim = RoadAim()
        #expect(aim.answer(isRight: false, byPerson: true) == .taken)
        #expect(aim.asks == 0)
    }
}
