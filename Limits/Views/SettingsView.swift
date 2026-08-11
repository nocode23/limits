import SwiftUI

struct SettingsView: View {
    let settings: AppSettings
    let claudeViewModel: UsageViewModel
    let chatGPTViewModel: ChatGPTViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            SettingsSection(title: "APPEARANCE") {
                TelemetrySegmentedControl(
                    options: DisplayStyle.allCases.map { (label: $0.label, value: $0) },
                    selection: displayStyleBinding
                )
                UsageDisplay(
                    style: settings.displayStyle,
                    title: "5H LIMIT",
                    percent: 62,
                    startedAt: Date().addingTimeInterval(-2 * 3600),
                    resetsAt: Date().addingTimeInterval(3 * 3600)
                )
                .padding(.top, 6)
            }

            SettingsSection(title: "MENU BAR") {
                TelemetrySegmentedControl(
                    options: MenuBarProvider.allCases.map { (label: $0.label, value: $0) },
                    selection: menuBarProviderBinding
                )
                // ChatGPT's windows aren't a fixed 5h/weekly pair like
                // Claude's, so there's nothing meaningful to toggle here —
                // MenuBarLabelView just shows whichever window it has.
                if settings.menuBarProvider == .claude {
                    TelemetrySegmentedControl(
                        options: MenuBarDisplayMode.allCases.map { (label: $0.label, value: $0) },
                        selection: menuBarModeBinding
                    )
                    .padding(.top, 6)
                }
            }

            SettingsSection(title: "UPDATES") {
                HStack {
                    Text("CHECK INTERVAL")
                        .placardStyle(size: 10)
                    Spacer()
                    intervalStepper
                }
            }

            SettingsSection(title: "PRIVACY") {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(isOn: rememberSignInsBinding) {
                        Text("REMEMBER SIGN-INS")
                            .placardStyle(size: 10)
                    }
                    .toggleStyle(.telemetry)
                    Text("Off signs you out immediately and future sign-ins are no longer saved permanently. App restart needed to fully apply.")
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            SettingsSection(title: "CLAUDE ACCOUNT") {
                accountRow(
                    state: claudeViewModel.connectionState,
                    disconnect: { await claudeViewModel.disconnect() }
                )
            }

            SettingsSection(title: "CHATGPT ACCOUNT") {
                accountRow(
                    state: chatGPTViewModel.connectionState,
                    disconnect: { await chatGPTViewModel.disconnect() }
                )
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(Theme.carbonBlack)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SETTINGS")
                .font(Theme.gaugeFont(size: 15))
                .tracking(3)
                .foregroundStyle(Theme.textPrimary)
            Rectangle()
                .fill(Theme.accent)
                .frame(height: 2)
        }
    }

    private var intervalStepper: some View {
        HStack(spacing: 10) {
            Button("−") { adjustInterval(by: -1) }
                .buttonStyle(.telemetry)
                .accessibilityLabel("Decrease check interval")
            Text("\(Int(settings.pollingIntervalMinutes)) MIN")
                .font(Theme.gaugeFont(size: 12))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 56)
            Button("+") { adjustInterval(by: 1) }
                .buttonStyle(.telemetry)
                .accessibilityLabel("Increase check interval")
        }
    }

    @ViewBuilder
    private func accountRow(
        state: ConnectionState,
        disconnect: @escaping () async -> Void
    ) -> some View {
        switch state {
        case .connected:
            HStack {
                Text("CONNECTED")
                    .placardStyle(size: 10, color: Theme.flagGreen)
                Spacer()
                Button("DISCONNECT") {
                    Task { await disconnect() }
                }
                .buttonStyle(.telemetryDestructive)
            }
        case .notConnected:
            Text("NOT CONNECTED")
                .placardStyle(size: 10)
        case .connecting:
            Text("CONNECTING…")
                .placardStyle(size: 10)
        }
    }

    private func adjustInterval(by delta: Double) {
        let newValue = (settings.pollingIntervalMinutes + delta).rounded()
        settings.pollingIntervalMinutes = min(60, max(1, newValue))
    }

    private var menuBarModeBinding: Binding<MenuBarDisplayMode> {
        Binding(
            get: { settings.menuBarDisplayMode },
            set: { settings.menuBarDisplayMode = $0 }
        )
    }

    private var menuBarProviderBinding: Binding<MenuBarProvider> {
        Binding(
            get: { settings.menuBarProvider },
            set: { settings.menuBarProvider = $0 }
        )
    }

    private var displayStyleBinding: Binding<DisplayStyle> {
        Binding(
            get: { settings.displayStyle },
            set: { settings.displayStyle = $0 }
        )
    }

    private var rememberSignInsBinding: Binding<Bool> {
        Binding(
            get: { settings.rememberSignIns },
            set: { settings.rememberSignIns = $0 }
        )
    }
}
