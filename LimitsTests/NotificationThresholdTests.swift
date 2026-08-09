import Testing
@testable import Limits

@Suite("NotificationThreshold")
struct NotificationThresholdTests {
    @Test func belowTwentyPercentNeverNotifies() {
        let result = NotificationThreshold.evaluate(percent: 15, lastThreshold: 0)
        #expect(result.newThreshold == 0)
        #expect(result.shouldNotify == false)
    }

    @Test func crossingTwentyPercentNotifiesOnce() {
        let result = NotificationThreshold.evaluate(percent: 25, lastThreshold: 0)
        #expect(result.newThreshold == 20)
        #expect(result.shouldNotify == true)
    }

    @Test func stayingInTheSameStepDoesNotRenotify() {
        let result = NotificationThreshold.evaluate(percent: 28, lastThreshold: 20)
        #expect(result.newThreshold == 20)
        #expect(result.shouldNotify == false)
    }

    @Test func crossingIntoALaterStepNotifiesAgain() {
        let result = NotificationThreshold.evaluate(percent: 85, lastThreshold: 20)
        #expect(result.newThreshold == 80)
        #expect(result.shouldNotify == true)
    }

    @Test func reachingOneHundredNotifies() {
        let result = NotificationThreshold.evaluate(percent: 100, lastThreshold: 80)
        #expect(result.newThreshold == 100)
        #expect(result.shouldNotify == true)
    }

    @Test func windowResetDropsThresholdWithoutNotifying() {
        // e.g. the 5h/7d window rolled over and usage is low again.
        let result = NotificationThreshold.evaluate(percent: 10, lastThreshold: 80)
        #expect(result.newThreshold == 0)
        #expect(result.shouldNotify == false)
    }

    @Test func subsequentCrossingAfterResetNotifiesAgain() {
        let afterReset = NotificationThreshold.evaluate(percent: 10, lastThreshold: 80)
        let crossing = NotificationThreshold.evaluate(percent: 25, lastThreshold: afterReset.newThreshold)
        #expect(crossing.shouldNotify == true)
    }
}
