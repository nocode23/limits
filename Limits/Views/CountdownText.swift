import SwiftUI

/// Live-ticking countdown to a reset time, formatted like a race-timing
/// clock: "04:23:10" under a day, "5D 19H" beyond that.
struct CountdownText: View {
    let resetsAt: Date

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Self.format(remaining: resetsAt.timeIntervalSince(context.date)))
        }
    }

    static func format(remaining: TimeInterval) -> String {
        let total = max(0, Int(remaining))
        let days = total / 86400
        if days > 0 {
            let hours = (total % 86400) / 3600
            return "\(days)D \(hours)H"
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
