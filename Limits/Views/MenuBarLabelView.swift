import SwiftUI

/// Compact 5-bar level meter for the menu bar, echoing the telemetry bar
/// used throughout the app — fills left to right as the highest limit rises.
struct MenuBarLabelView: View {
    let viewModel: UsageViewModel

    private let barCount = 5

    var body: some View {
        HStack(spacing: 4) {
            HStack(alignment: .bottom, spacing: 1.5) {
                ForEach(0..<barCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 0.5)
                        .fill(color(for: index))
                        .frame(width: 2.5, height: 4 + CGFloat(index) * 2)
                }
            }
            if let percent = displayedPercent {
                Text("\(percent)%")
            }
        }
    }

    private var displayedPercent: Int? {
        guard viewModel.connectionState == .connected else { return nil }
        switch viewModel.menuBarDisplayMode {
        case .session: return viewModel.snapshot?.sessionPercent
        case .weekly: return viewModel.snapshot?.weeklyPercent
        }
    }

    private func color(for index: Int) -> Color {
        guard let percent = displayedPercent else {
            return Color.secondary.opacity(0.4)
        }
        let threshold = (index + 1) * 20
        return percent >= threshold ? Theme.flagColor(for: percent) : Color.secondary.opacity(0.3)
    }
}
