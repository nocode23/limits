import SwiftUI

struct MenuBarLabelView: View {
    let viewModel: UsageViewModel

    var body: some View {
        Label(labelText, systemImage: "gauge")
    }

    private var labelText: String {
        guard viewModel.connectionState == .connected else { return "–" }
        let percents = [viewModel.snapshot?.sessionPercent, viewModel.snapshot?.weeklyPercent].compactMap { $0 }
        guard let highest = percents.max() else { return "–" }
        return "\(highest) %"
    }
}
