import SwiftUI

/// Self-contained Claude block — status, usage rows, and its own connect/
/// refresh/disconnect controls — reused by both the main window and the
/// menu bar popover.
struct ClaudeAccountSection: View {
    let viewModel: UsageViewModel
    let displayStyle: DisplayStyle
    /// Run before connecting — used by the menu bar popover to bring the
    /// main window forward first, since the login web view can only be
    /// mounted in one window at a time.
    var onConnect: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CLAUDE")
                .placardStyle(size: 9, color: Theme.racingRedText)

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
        }
        .sheet(isPresented: loginSheetBinding) {
            ClaudeLoginSheet(viewModel: viewModel)
        }
    }

    private var notConnectedView: some View {
        VStack(spacing: 10) {
            Text("NOT CONNECTED")
                .placardStyle()
            Button("CONNECT") {
                onConnect?()
                viewModel.startConnecting()
            }
            .buttonStyle(.telemetry)
        }
        .frame(maxWidth: .infinity)
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let snapshot = viewModel.snapshot {
                UsageDisplay(style: displayStyle, title: "5H LIMIT", percent: snapshot.sessionPercent, startedAt: snapshot.sessionStartedAt, resetsAt: snapshot.sessionResetsAt)
                Divider().background(Theme.hairline)
                UsageDisplay(style: displayStyle, title: "WEEKLY LIMIT", percent: snapshot.weeklyPercent, startedAt: snapshot.weeklyStartedAt, resetsAt: snapshot.weeklyResetsAt)

                HStack(spacing: 4) {
                    Text("UPDATED")
                        .placardStyle(size: 9)
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text(Formatters.relative.localizedString(for: snapshot.fetchedAt, relativeTo: context.date))
                    }
                    .font(Theme.placardFont(size: 9))
                    .foregroundStyle(Theme.textSecondary)
                }
            } else {
                ProgressView()
                    .tint(Theme.racingRed)
                    .frame(maxWidth: .infinity)
            }

            HStack {
                Button("REFRESH") {
                    Task { await viewModel.fetchUsage() }
                }
                .buttonStyle(.telemetryCompact)
                Button("DISCONNECT") {
                    Task { await viewModel.disconnect() }
                }
                .buttonStyle(.telemetryCompactDestructive)
            }
        }
    }

    private var loginSheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isShowingLogin },
            set: { isShowingLogin in
                // Escape / the sheet's own close control bypass the Cancel
                // button, so this is the only place that sees every dismissal
                // — without it, a pending connectTask and its KVO wait linger.
                if !isShowingLogin {
                    viewModel.cancelConnecting()
                } else {
                    viewModel.isShowingLogin = true
                }
            }
        )
    }
}
