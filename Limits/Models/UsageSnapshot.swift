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
        let session = Self.limit(kind: "session", in: response.limits)
        let weekly = Self.limit(kind: "weekly_all", in: response.limits)
        sessionPercent = session.map { Self.clampPercent($0.percent) }
        sessionResetsAt = session?.resetsAt
        weeklyPercent = weekly.map { Self.clampPercent($0.percent) }
        weeklyResetsAt = weekly?.resetsAt
        self.fetchedAt = fetchedAt
    }

    /// `isActive` is only meaningful as a tiebreaker when the API reports
    /// more than one entry of the same kind (e.g. a stale duplicate
    /// alongside the current one) — it isn't a guarantee that the single,
    /// legitimate entry for a kind will have it set to true. Preferring an
    /// active match but falling back to the first match of that kind avoids
    /// hiding an otherwise-valid limit just because isActive is false.
    private static func limit(kind: String, in limits: [UsageResponse.RateLimit]) -> UsageResponse.RateLimit? {
        let matching = limits.filter { $0.kind == kind }
        return matching.first { $0.isActive } ?? matching.first
    }

    /// Defends against a malformed API response reporting a percent outside
    /// 0...100, which would otherwise throw off gauges and progress bars.
    private static func clampPercent(_ percent: Int) -> Int {
        min(100, max(0, percent))
    }
}
