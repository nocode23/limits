import SwiftUI

struct UsageRow: View {
    let title: String
    let percent: Int?
    let resetsAt: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .bold()
            if let percent {
                ProgressView(value: Double(percent), total: 100)
                    .tint(color(for: percent))
                HStack {
                    Text("\(percent) % využito")
                    Spacer()
                    if let resetsAt {
                        HStack(spacing: 4) {
                            Text("reset")
                            Text(resetsAt, style: .relative)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("Data nejsou k dispozici")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func color(for percent: Int) -> Color {
        switch percent {
        case ..<60: .green
        case 60..<85: .yellow
        default: .red
        }
    }
}
