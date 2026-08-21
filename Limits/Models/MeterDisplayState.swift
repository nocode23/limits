import SwiftUI

/// The 5-bar level meter reading shared by the menu bar label and the dock
/// icon overlay, so the two surfaces can never drift out of sync with each
/// other's color/threshold logic.
struct MeterDisplayState: Equatable {
    static let barCount = 5

    let percent: Int?

    func barColor(at index: Int) -> Color {
        guard let percent else { return Color.secondary.opacity(0.3) }
        let threshold = (index + 1) * 20
        return percent >= threshold ? Theme.flagColor(for: percent) : Color.secondary.opacity(0.3)
    }
}
