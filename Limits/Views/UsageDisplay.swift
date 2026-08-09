import SwiftUI

/// Routes to whichever of the four display styles is selected in Settings.
struct UsageDisplay: View {
    let style: DisplayStyle
    let title: String
    let percent: Int?
    let startedAt: Date?
    let resetsAt: Date?

    var body: some View {
        switch style {
        case .hud:
            HUDUsageRow(title: title, percent: percent, startedAt: startedAt, resetsAt: resetsAt)
        case .timingTower:
            TimingTowerRow(title: title, percent: percent, startedAt: startedAt, resetsAt: resetsAt)
        case .gaugeDial:
            GaugeDialRow(title: title, percent: percent, startedAt: startedAt, resetsAt: resetsAt)
        case .pitBoard:
            PitBoardRow(title: title, percent: percent, startedAt: startedAt, resetsAt: resetsAt)
        }
    }
}
