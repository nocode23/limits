import Foundation
import Testing
@testable import Limits

@Suite("ChatGPTUsageSnapshot")
struct ChatGPTUsageSnapshotTests {
    private func makeResponse(
        primary: ChatGPTUsageResponse.RateLimit.Window? = nil,
        secondary: ChatGPTUsageResponse.RateLimit.Window? = nil
    ) -> ChatGPTUsageResponse {
        ChatGPTUsageResponse(rateLimit: .init(primaryWindow: primary, secondaryWindow: secondary))
    }

    @Test func weeklyWindowGetsWeeklyLabel() {
        let resetAt = Date(timeIntervalSince1970: 1_000_000).timeIntervalSince1970
        let window = ChatGPTUsageResponse.RateLimit.Window(
            usedPercent: 42,
            limitWindowSeconds: 604_800,
            resetAt: resetAt
        )
        let snapshot = ChatGPTUsageSnapshot(response: makeResponse(primary: window), fetchedAt: .now)

        #expect(snapshot.primary?.label == "WEEKLY LIMIT")
        #expect(snapshot.primary?.percent == 42)
        #expect(snapshot.primary?.resetsAt == Date(timeIntervalSince1970: resetAt))
        #expect(snapshot.primary?.startedAt == Date(timeIntervalSince1970: resetAt - 604_800))
    }

    @Test func hourlyWindowGetsHourLabel() {
        let window = ChatGPTUsageResponse.RateLimit.Window(
            usedPercent: 10,
            limitWindowSeconds: 10_800, // 3 hours
            resetAt: 1_000_000
        )
        let snapshot = ChatGPTUsageSnapshot(response: makeResponse(secondary: window), fetchedAt: .now)

        #expect(snapshot.secondary?.label == "3H LIMIT")
        #expect(snapshot.primary == nil)
    }

    @Test func missingWindowsAreNil() {
        let snapshot = ChatGPTUsageSnapshot(response: makeResponse(), fetchedAt: .now)
        #expect(snapshot.primary == nil)
        #expect(snapshot.secondary == nil)
    }

    @Test func percentAboveOneHundredIsClamped() {
        let window = ChatGPTUsageResponse.RateLimit.Window(
            usedPercent: 143,
            limitWindowSeconds: 3600,
            resetAt: 1_000_000
        )
        let snapshot = ChatGPTUsageSnapshot(response: makeResponse(primary: window), fetchedAt: .now)
        #expect(snapshot.primary?.percent == 100)
    }

    @Test func negativePercentIsClampedToZero() {
        let window = ChatGPTUsageResponse.RateLimit.Window(
            usedPercent: -12,
            limitWindowSeconds: 3600,
            resetAt: 1_000_000
        )
        let snapshot = ChatGPTUsageSnapshot(response: makeResponse(primary: window), fetchedAt: .now)
        #expect(snapshot.primary?.percent == 0)
    }
}
