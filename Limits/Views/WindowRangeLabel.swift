import SwiftUI

/// Compact "OD 8.8 16:36 → DO 8.8 20:59" line shared by every display style.
struct WindowRangeLabel: View {
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        if let startedAt, let resetsAt {
            HStack(spacing: 4) {
                Text("OD")
                    .placardStyle(size: 8)
                Text(Formatters.clockRange.string(from: startedAt))
                    .font(Theme.gaugeFont(size: 9, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Text("→")
                    .foregroundStyle(Theme.textSecondary)
                Text("DO")
                    .placardStyle(size: 8)
                Text(Formatters.clockRange.string(from: resetsAt))
                    .font(Theme.gaugeFont(size: 9, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
