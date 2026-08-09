import Foundation

struct ChatGPTUsageSnapshot: Sendable, Equatable {
    struct Window: Sendable, Equatable {
        let label: String
        let percent: Int
        let startedAt: Date
        let resetsAt: Date
    }

    let primary: Window?
    let secondary: Window?
    let fetchedAt: Date

    init(response: ChatGPTUsageResponse, fetchedAt: Date) {
        primary = Self.makeWindow(response.rateLimit.primaryWindow)
        secondary = Self.makeWindow(response.rateLimit.secondaryWindow)
        self.fetchedAt = fetchedAt
    }

    private static func makeWindow(_ window: ChatGPTUsageResponse.RateLimit.Window?) -> Window? {
        guard let window else { return nil }
        let resetsAt = Date(timeIntervalSince1970: window.resetAt)
        let startedAt = resetsAt.addingTimeInterval(-TimeInterval(window.limitWindowSeconds))
        return Window(
            label: Self.label(forSeconds: window.limitWindowSeconds),
            percent: clampPercent(window.usedPercent),
            startedAt: startedAt,
            resetsAt: resetsAt
        )
    }

    /// Defends against a malformed API response reporting a percent outside
    /// 0...100, which would otherwise throw off gauges and progress bars.
    private static func clampPercent(_ percent: Int) -> Int {
        min(100, max(0, percent))
    }

    /// The API doesn't name its windows, only their length — so the label is
    /// derived rather than assumed, in case other plans expose a shorter
    /// second window (e.g. a few hours) alongside the weekly one.
    private static func label(forSeconds seconds: Int) -> String {
        guard seconds > 0 else { return "LIMIT" }
        if seconds % 604_800 == 0 {
            let weeks = seconds / 604_800
            return weeks == 1 ? "WEEKLY LIMIT" : "\(weeks)W LIMIT"
        }
        if seconds % 86_400 == 0 {
            let days = seconds / 86_400
            return "\(days)D LIMIT"
        }
        let hours = max(1, seconds / 3600)
        return "\(hours)H LIMIT"
    }
}
