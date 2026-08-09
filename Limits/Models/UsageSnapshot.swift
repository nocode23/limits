import Foundation

struct UsageSnapshot: Sendable, Equatable {
    let sessionPercent: Int?
    let sessionResetsAt: Date?
    let weeklyPercent: Int?
    let weeklyResetsAt: Date?
    let fetchedAt: Date

    /// The API only reports when a window resets, not when it started.
    /// Both window lengths are fixed (Anthropic's own field names call them
    /// "five_hour" and "seven_day"), so the start time is just reset − length.
    var sessionStartedAt: Date? {
        sessionResetsAt?.addingTimeInterval(-5 * 3600)
    }

    var weeklyStartedAt: Date? {
        weeklyResetsAt?.addingTimeInterval(-7 * 24 * 3600)
    }

    init(response: UsageResponse, fetchedAt: Date) {
        let session = response.limits.first { $0.kind == "session" && $0.isActive }
        let weekly = response.limits.first { $0.kind == "weekly_all" && $0.isActive }
        sessionPercent = session.map { Self.clampPercent($0.percent) }
        sessionResetsAt = session?.resetsAt
        weeklyPercent = weekly.map { Self.clampPercent($0.percent) }
        weeklyResetsAt = weekly?.resetsAt
        self.fetchedAt = fetchedAt
    }

    /// Defends against a malformed API response reporting a percent outside
    /// 0...100, which would otherwise throw off gauges and progress bars.
    private static func clampPercent(_ percent: Int) -> Int {
        min(100, max(0, percent))
    }
}
