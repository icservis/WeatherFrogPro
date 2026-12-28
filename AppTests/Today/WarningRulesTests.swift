import CoreGraphics
import Foundation
import Testing
import WeatherFrogKit

struct WarningRulesTests {
    private func warning(_ summary: String, _ severity: OfficialWarning.Severity) throws -> OfficialWarning {
        OfficialWarning(
            agency: "Sample", summary: summary, region: nil, severity: severity,
            detailsURL: try #require(URL(string: "https://example.com")))
    }

    @Test func theMostSevereComesFirstAndTheRestAsDelivered() throws {
        let delivered = [
            try warning("a", .minor), try warning("b", .unknown), try warning("c", .severe), try warning("d", .minor),
            try warning("e", .extreme), try warning("f", .moderate), try warning("g", .severe),
        ]
        #expect(delivered.bySeverity.map(\.summary) == ["e", "c", "g", "f", "a", "d", "b"])
    }

    @Test func anExactCopyIsLeftOut() throws {
        let delivered = [
            try warning("a", .minor), try warning("a", .minor), try warning("a", .severe), try warning("b", .minor),
        ]
        #expect(delivered.bySeverity.map(\.summary) == ["a", "a", "b"])
        #expect(delivered.bySeverity.map(\.severity) == [.severe, .minor, .minor])
    }

    @Test(arguments: [(1, 344.0), (2, 344), (3, 196), (4, 150), (9, 150)])
    func theNumberDecidesHowHighTheSheetComes(count: Int, rim: CGFloat) {
        #expect(WarningsRim.rim(count: count, page: nil) == rim)
        #expect(WarningsRim.rim(count: count, page: 406) == rim)
    }

    @Test func aScrolledPageIsCoveredAndItsFrogComesAlong() {
        let rim = WarningsRim.rim(count: 1, page: 127)
        #expect(rim == 127)
        let motion = SheetMotion(
            size: CGSize(width: 402, height: 874), rim: rim, page: FrogStand(x: 160, rim: 127, width: 230))
        #expect(motion.hasFrog && motion.rim == 127)
    }
}
