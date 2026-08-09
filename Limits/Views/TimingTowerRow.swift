import SwiftUI

/// Style B — broadcast timing tower: chunky filled/unfilled blocks, a
/// letter chip standing in for the sector name.
struct TimingTowerRow: View {
    let title: String
    let percent: Int?
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(String(title.prefix(1)))
                    .font(Theme.gaugeFont(size: 11))
                    .foregroundStyle(Theme.carbonBlack)
                    .frame(width: 18, height: 18)
                    .background(percent.map(Theme.flagColor(for:)) ?? Theme.hairline)
                    .clipShape(RoundedRectangle(cornerRadius: 3))

                if let percent {
                    BlockBar(percent: percent)
                    Text("\(percent)%")
                        .font(Theme.gaugeFont(size: 13))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 40, alignment: .trailing)
                } else {
                    Text("—")
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if resetsAt != nil {
                HStack {
                    Spacer(minLength: 26)
                    tick
                    if let resetsAt {
                        Text("RESET")
                            .placardStyle(size: 8)
                        CountdownText(resetsAt: resetsAt)
                            .font(Theme.gaugeFont(size: 9))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    tick
                }
                WindowRangeLabel(startedAt: startedAt, resetsAt: resetsAt)
                    .padding(.leading, 26)
            }
        }
    }

    private var tick: some View {
        Rectangle().fill(Theme.hairline).frame(width: 14, height: 1)
    }
}

private struct BlockBar: View {
    let percent: Int
    private let segmentCount = 10

    var body: some View {
        let filled = Int((Double(percent) / 100.0 * Double(segmentCount)).rounded())
        HStack(spacing: 2) {
            ForEach(0..<segmentCount, id: \.self) { index in
                Rectangle()
                    .fill(index < filled ? Theme.flagColor(for: percent) : Theme.hairline)
            }
        }
        .frame(width: 90, height: 14)
        .animation(.easeOut(duration: 0.4), value: percent)
    }
}
