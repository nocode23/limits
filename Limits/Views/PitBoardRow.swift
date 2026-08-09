import SwiftUI

/// Style D — digital pit board: big bold numerals, minimal chrome.
struct PitBoardRow: View {
    let title: String
    let percent: Int?
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .placardStyle(size: 9)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(percent.map { "\($0)" } ?? "––")
                    .font(Theme.gaugeFont(size: 34, weight: .heavy))
                    .foregroundStyle(percent.map(Theme.flagColor(for:)) ?? Theme.textSecondary)
                Text("%")
                    .font(Theme.gaugeFont(size: 16, weight: .heavy))
                    .foregroundStyle(Theme.textSecondary)
            }
            if let resetsAt {
                HStack(spacing: 4) {
                    Text("RESET")
                        .placardStyle(size: 8)
                    CountdownText(resetsAt: resetsAt)
                        .font(Theme.gaugeFont(size: 10))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            WindowRangeLabel(startedAt: startedAt, resetsAt: resetsAt)
        }
    }
}
