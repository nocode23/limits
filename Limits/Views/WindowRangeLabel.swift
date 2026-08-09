import SwiftUI

/// Compact "FROM 8/9 16:36 → TO 8/9 20:59" line shared by every display style.
struct WindowRangeLabel: View {
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        if let startedAt, let resetsAt {
            HStack(spacing: 4) {
                Text("FROM")
                    .placardStyle(size: 8)
                Text(Formatters.clockRange.string(from: startedAt))
                    .font(Theme.gaugeFont(size: 9, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Text("→")
                    .foregroundStyle(Theme.textSecondary)
                Text("TO")
                    .placardStyle(size: 8)
                Text(Formatters.clockRange.string(from: resetsAt))
                    .font(Theme.gaugeFont(size: 9, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
