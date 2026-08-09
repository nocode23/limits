import SwiftUI

/// Style A — HUD telemetry: thin glowing segmented bar, live countdown.
struct HUDUsageRow: View {
    let title: String
    let percent: Int?
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .placardStyle()
                Spacer()
                if let resetsAt {
                    HStack(spacing: 4) {
                        Text("RESET")
                            .placardStyle(size: 9)
                        CountdownText(resetsAt: resetsAt)
                            .font(Theme.gaugeFont(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }

            if let percent {
                HStack(alignment: .center, spacing: 10) {
                    TelemetryBar(percent: percent)
                    Text("\(percent)%")
                        .font(Theme.gaugeFont(size: 20))
                        .foregroundStyle(Theme.flagColor(for: percent))
                        .frame(width: 56, alignment: .trailing)
                }
                WindowRangeLabel(startedAt: startedAt, resetsAt: resetsAt)
            } else {
                Text("Data nejsou k dispozici")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}
