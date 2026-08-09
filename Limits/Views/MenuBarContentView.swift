import AppKit
import SwiftUI

struct MenuBarContentView: View {
    let viewModel: UsageViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("LIMITS")
                    .font(Theme.gaugeFont(size: 13))
                    .tracking(3)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                SettingsLink {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Nastavení")
            }
            Rectangle()
                .fill(Theme.racingRed)
                .frame(height: 2)

            switch viewModel.connectionState {
            case .connecting:
                ProgressView()
                    .tint(Theme.racingRed)
                    .frame(maxWidth: .infinity)
            case .notConnected:
                notConnectedView
            case .connected:
                connectedView
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage.uppercased())
                    .placardStyle(size: 9, color: Theme.racingRedText)
            }

            Divider().background(Theme.hairline)

            HStack(spacing: 6) {
                Button("OBNOVIT") {
                    Task { await viewModel.fetchUsage() }
                }
                .buttonStyle(.telemetryCompact)
                if viewModel.connectionState == .connected {
                    Button("ODPOJIT") {
                        Task { await viewModel.disconnect() }
                    }
                    .buttonStyle(.telemetryCompactDestructive)
                }
                Spacer()
                Button("UKONČIT") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.telemetryCompact)
            }
        }
        .padding(16)
        .frame(width: 320)
        .background(Theme.carbonBlack)
        .preferredColorScheme(.dark)
    }

    private var notConnectedView: some View {
        VStack(spacing: 10) {
            Text("NEPŘIPOJENO K CLAUDE ÚČTU")
                .placardStyle()
            Button("PŘIPOJIT CLAUDE") {
                // The login web view lives once, in the main window's sheet —
                // showing it here too would mean the same WKWebView instance
                // getting mounted into two windows at once, leaving one blank.
                // `openWindow(id:)` doesn't reliably reuse an existing window
                // here, so only fall back to it when none is open yet.
                showMainWindow()
                viewModel.startConnecting()
            }
            .buttonStyle(.telemetry)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func showMainWindow() {
        // Regular titled windows only — excludes the MenuBarExtra's own
        // borderless popover, which is also in NSApp.windows.
        if let window = NSApp.windows.first(where: { $0.styleMask.contains(.titled) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let snapshot = viewModel.snapshot {
                UsageDisplay(style: viewModel.displayStyle, title: "SESSION · 5H", percent: snapshot.sessionPercent, startedAt: snapshot.sessionStartedAt, resetsAt: snapshot.sessionResetsAt)
                UsageDisplay(style: viewModel.displayStyle, title: "WEEKLY LIMIT", percent: snapshot.weeklyPercent, startedAt: snapshot.weeklyStartedAt, resetsAt: snapshot.weeklyResetsAt)
            } else {
                ProgressView()
                    .tint(Theme.racingRed)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}
