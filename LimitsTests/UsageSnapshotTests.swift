import Foundation
import Testing
@testable import Limits

@Suite("UsageSnapshot")
struct UsageSnapshotTests {
    private func makeResponse(
        sessionPercent: Int? = nil,
        sessionResetsAt: Date? = nil,
        weeklyPercent: Int? = nil,
        weeklyResetsAt: Date? = nil
    ) -> UsageResponse {
        var limits: [UsageResponse.RateLimit] = []
        if let sessionPercent {
            limits.append(
                UsageResponse.RateLimit(
                    group: "session",
                    kind: "session",
                    percent: sessionPercent,
                    isActive: true,
                    resetsAt: sessionResetsAt,
                    severity: "normal"
                )
            )
        }
        if let weeklyPercent {
            limits.append(
                UsageResponse.RateLimit(
                    group: "weekly",
                    kind: "weekly_all",
                    percent: weeklyPercent,
                    isActive: true,
                    resetsAt: weeklyResetsAt,
                    severity: "normal"
                )
            )
        }
        return UsageResponse(limits: limits)
    }

    @Test func sessionStartedAtIsFiveHoursBeforeReset() {
        let resetsAt = Date(timeIntervalSince1970: 100_000)
        let response = makeResponse(sessionPercent: 42, sessionResetsAt: resetsAt)
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.sessionPercent == 42)
        #expect(snapshot.sessionStartedAt == resetsAt.addingTimeInterval(-5 * 3600))
    }

    @Test func weeklyStartedAtIsSevenDaysBeforeReset() {
        let resetsAt = Date(timeIntervalSince1970: 1_000_000)
        let response = makeResponse(weeklyPercent: 7, weeklyResetsAt: resetsAt)
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.weeklyPercent == 7)
        #expect(snapshot.weeklyStartedAt == resetsAt.addingTimeInterval(-7 * 24 * 3600))
    }

    @Test func missingWindowLeavesEverythingNil() {
        let response = makeResponse()
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.sessionPercent == nil)
        #expect(snapshot.sessionResetsAt == nil)
        #expect(snapshot.sessionStartedAt == nil)
        #expect(snapshot.weeklyPercent == nil)
        #expect(snapshot.weeklyStartedAt == nil)
    }

    @Test func inactiveDuplicateIsIgnoredInFavorOfActiveEntry() {
        let response = UsageResponse(limits: [
            UsageResponse.RateLimit(
                group: "session",
                kind: "session",
                percent: 99,
                isActive: false,
                resetsAt: nil,
                severity: "normal"
            ),
            UsageResponse.RateLimit(
                group: "session",
                kind: "session",
                percent: 30,
                isActive: true,
                resetsAt: nil,
                severity: "normal"
            ),
        ])
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.sessionPercent == 30)
    }

    /// isActive is only a tiebreaker between duplicates (see the test
    /// above) — it isn't a guarantee that the sole, legitimate entry for a
    /// kind is marked active. Real responses have shown the weekly entry
    /// with isActive: false while still being the correct, current window,
    /// so the single entry must still be used as a fallback rather than
    /// hidden.
    @Test func inactiveOnlyEntryIsStillUsedAsFallback() {
        let response = UsageResponse(limits: [
            UsageResponse.RateLimit(
                group: "weekly",
                kind: "weekly_all",
                percent: 55,
                isActive: false,
                resetsAt: nil,
                severity: "normal"
            ),
        ])
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.weeklyPercent == 55)
    }

    @Test func percentAboveOneHundredIsClamped() {
        let response = makeResponse(sessionPercent: 130)
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.sessionPercent == 100)
    }

    @Test func negativePercentIsClampedToZero() {
        let response = makeResponse(weeklyPercent: -5)
        let snapshot = UsageSnapshot(response: response, fetchedAt: .now)

        #expect(snapshot.weeklyPercent == 0)
    }
}
