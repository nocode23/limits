import SwiftUI

/// Compact 5-bar level meter for the menu bar, echoing the telemetry bar
/// used throughout the app — fills left to right as the highest limit rises.
/// Falls back to a plain gauge glyph when there's no percent to show yet,
/// since faint/empty bars would otherwise be invisible against the menu bar.
struct MenuBarLabelView: View {
    let settings: AppSettings
    let claudeViewModel: UsageViewModel
    let chatGPTViewModel: ChatGPTViewModel

    private let barCount = 5

    var body: some View {
        Group {
            if let percent = displayedPercent {
                HStack(spacing: 4) {
                    HStack(alignment: .bottom, spacing: 1.5) {
                        ForEach(0..<barCount, id: \.self) { index in
                            RoundedRectangle(cornerRadius: 0.5)
                                .fill(color(for: index, percent: percent))
                                .frame(width: 2.5, height: 4 + CGFloat(index) * 2)
                        }
                    }
                    Text("\(percent)%")
                }
            } else {
                Image(systemName: "gauge")
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: String {
        switch settings.menuBarProvider {
        case .claude:
            guard let percent = displayedPercent else { return "Limits, Claude not connected" }
            let windowLabel = settings.menuBarDisplayMode == .session ? "session" : "weekly limit"
            return "Limits, Claude \(windowLabel) \(percent)% used"
        case .chatGPT:
            guard let percent = displayedPercent else { return "Limits, ChatGPT not connected" }
            let windowLabel = chatGPTWindow?.label.localizedLowercase ?? "limit"
            return "Limits, ChatGPT \(windowLabel) \(percent)% used"
        }
    }

    private var displayedPercent: Int? {
        switch settings.menuBarProvider {
        case .claude:
            guard claudeViewModel.connectionState == .connected else { return nil }
            switch settings.menuBarDisplayMode {
            case .session: return claudeViewModel.snapshot?.sessionPercent
            case .weekly: return claudeViewModel.snapshot?.weeklyPercent
            }
        case .chatGPT:
            guard chatGPTViewModel.connectionState == .connected else { return nil }
            return chatGPTWindow?.percent
        }
    }

    /// ChatGPT's two windows aren't a fixed "5h vs weekly" pair like Claude's —
    /// which ones a plan exposes (and in which slot) varies, so the menu bar
    /// just shows whichever window is actually present rather than offering a
    /// session/weekly toggle that could point at an empty slot.
    private var chatGPTWindow: ChatGPTUsageSnapshot.Window? {
        chatGPTViewModel.snapshot?.primary ?? chatGPTViewModel.snapshot?.secondary
    }

    private func color(for index: Int, percent: Int) -> Color {
        let threshold = (index + 1) * 20
        return percent >= threshold ? Theme.flagColor(for: percent) : Color.secondary.opacity(0.3)
    }
}
