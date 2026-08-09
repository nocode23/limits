import SwiftUI

/// Style C — cockpit rev-counter dial: radial arc fill with a centered
/// numeral, like a car's analog gauge.
struct GaugeDialRow: View {
    let title: String
    let percent: Int?
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(Theme.hairline, lineWidth: 6)
                if let percent {
                    Circle()
                        .trim(from: 0, to: CGFloat(percent) / 100)
                        .stroke(Theme.flagColor(for: percent), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .shadow(color: Theme.flagColor(for: percent).opacity(0.6), radius: 4)
                        .animation(.easeOut(duration: 0.4), value: percent)
                }
                VStack(spacing: 0) {
                    Text(percent.map { "\($0)" } ?? "—")
                        .font(Theme.gaugeFont(size: 22))
                        .foregroundStyle(percent.map(Theme.flagColor(for:)) ?? Theme.textSecondary)
                    Text("%")
                        .font(Theme.gaugeFont(size: 9))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 76, height: 76)

            Text(title)
                .placardStyle(size: 9)

            if let resetsAt {
                CountdownText(resetsAt: resetsAt)
                    .font(Theme.gaugeFont(size: 9))
                    .foregroundStyle(Theme.textSecondary)
            }

            WindowRangeLabel(startedAt: startedAt, resetsAt: resetsAt)
        }
        .frame(maxWidth: .infinity)
    }
}
