import Foundation
import Testing
@testable import WeatherFrogKit

@Suite struct RefreshPolicyTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func later(_ seconds: TimeInterval) -> Date { now.addingTimeInterval(seconds) }

    private func wake(_ attention: Attention, expiry: TimeInterval?, complete: Bool, asked: TimeInterval?) -> Date? {
        RefreshPolicy.wake(
            attention: attention, nextExpiry: expiry.map(later), isComplete: complete,
            lastAsk: asked.map(later), now: now)
    }

    @Test(arguments: [true, false])
    func hiddenNeverAsksButStillWakesForTheExpiry(hasHours: Bool) {
        #expect(!RefreshPolicy.shouldAsk(attention: .hidden, hasHours: hasHours, lastAsk: nil, now: now))
        #expect(wake(.hidden, expiry: 500, complete: false, asked: nil) == later(500))
        #expect(wake(.hidden, expiry: nil, complete: false, asked: -7200) == nil)
    }

    @Test func frontAlwaysAsks() {
        #expect(RefreshPolicy.shouldAsk(attention: .front, hasHours: true, lastAsk: now, now: now))
    }

    @Test func visibleAsksAfterHalfAnHourOrWithoutHours() {
        func asks(hasHours: Bool, asked: TimeInterval) -> Bool {
            RefreshPolicy.shouldAsk(attention: .visible, hasHours: hasHours, lastAsk: later(asked), now: now)
        }
        #expect(!asks(hasHours: true, asked: -1799))
        #expect(asks(hasHours: true, asked: -1800))
        #expect(asks(hasHours: false, asked: 0))
    }

    @Test func aCompleteForecastOnlyWaitsForItsExpiry() {
        for attention in [Attention.front, .visible, .hidden] {
            #expect(wake(attention, expiry: 3600, complete: true, asked: 0) == later(3600))
        }
    }

    @Test func frontRetriesAMissingPartWithinAMinute() {
        #expect(wake(.front, expiry: 3600, complete: false, asked: -500) == later(60))
        #expect(wake(.front, expiry: 10, complete: false, asked: 0) == later(10))
    }

    @Test func visibleRetriesAMissingPartHalfAnHourAfterTheLastAsk() {
        #expect(wake(.visible, expiry: 3600, complete: false, asked: -600) == later(1200))
        #expect(wake(.visible, expiry: 900, complete: false, asked: -600) == later(900))
    }

    @Test func anOldAskNeverGivesAWakeInThePast() {
        #expect(wake(.visible, expiry: 3600, complete: false, asked: -7200) == later(60))
        #expect(wake(.visible, expiry: 3600, complete: false, asked: nil) == later(60))
    }

    @Test func aFailureIsTriedAgainOnlyWhileSomebodyLooks() {
        let broken = ForecastError.unavailable(detail: "")
        func retry(_ error: ForecastError, _ attention: Attention) -> Date? {
            RefreshPolicy.retry(after: error, attention: attention, failedAt: now)
        }
        #expect(retry(.offline, .front) == later(60))
        #expect(retry(.offline, .visible) == later(60))
        #expect(retry(.offline, .hidden) == nil)
        #expect(retry(broken, .front) == later(60))
        #expect(retry(broken, .visible) == later(1800))
        #expect(retry(broken, .hidden) == nil)
    }
}
