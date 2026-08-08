import Foundation

struct UsageSnapshot: Sendable, Equatable {
    let sessionPercent: Int?
    let sessionResetsAt: Date?
    let weeklyPercent: Int?
    let weeklyResetsAt: Date?
    let fetchedAt: Date

    init(response: UsageResponse, fetchedAt: Date) {
        let session = response.limits.first { $0.kind == "session" }
        let weekly = response.limits.first { $0.kind == "weekly_all" }
        sessionPercent = session?.percent
        sessionResetsAt = session?.resetsAt
        weeklyPercent = weekly?.percent
        weeklyResetsAt = weekly?.resetsAt
        self.fetchedAt = fetchedAt
    }
}
