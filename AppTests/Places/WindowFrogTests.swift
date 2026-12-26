import Foundation
import Testing

@MainActor
struct WindowFrogTests {
    private let window = WindowState()
    private let today = UUID()
    private let list = UUID()
    private let onToday = FrogStand(x: 62, rim: 406, width: 320)
    private let onList = FrogStand(x: 160, rim: 156, width: 230)

    @Test func theFrogOfThePageThatCameLastCounts() {
        window.setFrog(today, at: onToday)
        window.setFrog(list, at: onList)
        #expect(window.pageFrog?.id == list)
    }

    /// The page that goes is laid out once more after the other has come, and only then it is gone.
    @Test func aPageThatGoesDoesNotTakeTheFrogOfTheOther() {
        window.setFrog(today, at: onToday)
        window.setFrog(list, at: onList)
        window.setFrog(today, at: FrogStand(x: 62, rim: 354, width: 320))
        window.setFrog(today, at: nil)
        window.page = .places
        #expect(window.pageFrog?.stand == onList)
        #expect(window.lastFrog?.stand == onList)
    }

    @Test func aFrogScrolledAwayIsNowhereUntilHeIsBack() {
        window.setFrog(list, at: onList)
        window.setFrog(list, at: nil)
        #expect(window.pageFrog == nil)
        window.setFrog(list, at: onList)
        #expect(window.pageFrog?.stand == onList)
    }
}
