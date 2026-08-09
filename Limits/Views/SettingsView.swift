import SwiftUI

struct SettingsView: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            SettingsSection(title: "VZHLED") {
                TelemetrySegmentedControl(
                    options: DisplayStyle.allCases.map { (label: $0.label, value: $0) },
                    selection: displayStyleBinding
                )
                UsageDisplay(
                    style: viewModel.displayStyle,
                    title: "SESSION · 5H",
                    percent: 62,
                    startedAt: Date().addingTimeInterval(-2 * 3600),
                    resetsAt: Date().addingTimeInterval(3 * 3600)
                )
                .padding(.top, 6)
            }

            SettingsSection(title: "HORNÍ LIŠTA") {
                TelemetrySegmentedControl(
                    options: MenuBarDisplayMode.allCases.map { (label: $0.label, value: $0) },
                    selection: menuBarModeBinding
                )
            }

            SettingsSection(title: "AKTUALIZACE") {
                HStack {
                    Text("INTERVAL KONTROLY")
                        .placardStyle(size: 10)
                    Spacer()
                    intervalStepper
                }
            }

            SettingsSection(title: "ÚČET") {
                accountRow
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(Theme.carbonBlack)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NASTAVENÍ")
                .font(Theme.gaugeFont(size: 15))
                .tracking(3)
                .foregroundStyle(Theme.textPrimary)
            Rectangle()
                .fill(Theme.racingRed)
                .frame(height: 2)
        }
    }

    private var intervalStepper: some View {
        HStack(spacing: 10) {
            Button("−") { adjustInterval(by: -1) }
                .buttonStyle(.telemetry)
            Text("\(Int(viewModel.pollingIntervalMinutes)) MIN")
                .font(Theme.gaugeFont(size: 12))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 56)
            Button("+") { adjustInterval(by: 1) }
                .buttonStyle(.telemetry)
        }
    }

    @ViewBuilder
    private var accountRow: some View {
        switch viewModel.connectionState {
        case .connected:
            HStack {
                Text("PŘIPOJENO")
                    .placardStyle(size: 10, color: Theme.flagGreen)
                Spacer()
                Button("ODPOJIT") {
                    Task { await viewModel.disconnect() }
                }
                .buttonStyle(.telemetryDestructive)
            }
        case .notConnected:
            Text("NEPŘIPOJENO")
                .placardStyle(size: 10)
        case .connecting:
            Text("PŘIPOJOVÁNÍ…")
                .placardStyle(size: 10)
        }
    }

    private func adjustInterval(by delta: Double) {
        let newValue = (viewModel.pollingIntervalMinutes + delta).rounded()
        viewModel.pollingIntervalMinutes = min(60, max(1, newValue))
    }

    private var menuBarModeBinding: Binding<MenuBarDisplayMode> {
        Binding(
            get: { viewModel.menuBarDisplayMode },
            set: { viewModel.menuBarDisplayMode = $0 }
        )
    }

    private var displayStyleBinding: Binding<DisplayStyle> {
        Binding(
            get: { viewModel.displayStyle },
            set: { viewModel.displayStyle = $0 }
        )
    }
}
