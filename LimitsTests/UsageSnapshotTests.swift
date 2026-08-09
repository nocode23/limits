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
}
