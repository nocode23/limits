import Foundation

/// Pure step-threshold logic for usage notifications, kept separate from
/// `UsageViewModel` so it can be tested without spinning up the whole app.
enum NotificationThreshold {
    struct Result: Equatable {
        let newThreshold: Int
        let shouldNotify: Bool
    }

    /// Buckets `percent` into 20-point steps (0, 20, 40, 60, 80, 100) and
    /// decides whether that's a *new* step worth notifying about.
    static func evaluate(percent: Int, lastThreshold: Int) -> Result {
        let threshold = (percent / 20) * 20
        let shouldNotify = threshold > lastThreshold && threshold > 0
        return Result(newThreshold: threshold, shouldNotify: shouldNotify)
    }
}
