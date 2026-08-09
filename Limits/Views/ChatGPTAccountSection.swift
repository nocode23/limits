import SwiftUI

/// Self-contained ChatGPT block, mirroring `ClaudeAccountSection`. Window
/// labels come from the snapshot itself (the API reports window length, not
/// a name), and the secondary window is only rendered when the plan
/// actually exposes one.
struct ChatGPTAccountSection: View {
    let viewModel: ChatGPTViewModel
    let displayStyle: DisplayStyle
    /// Run before connecting — used by the menu bar popover to bring the
    /// main window forward first, since the login web view can only be
    /// mounted in one window at a time.
    var onConnect: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CHATGPT")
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
            ChatGPTLoginSheet(viewModel: viewModel)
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
                if let primary = snapshot.primary {
                    UsageDisplay(style: displayStyle, title: primary.label, percent: primary.percent, startedAt: primary.startedAt, resetsAt: primary.resetsAt)
                }
                if let secondary = snapshot.secondary {
                    Divider().background(Theme.hairline)
                    UsageDisplay(style: displayStyle, title: secondary.label, percent: secondary.percent, startedAt: secondary.startedAt, resetsAt: secondary.resetsAt)
                }
                if snapshot.primary == nil && snapshot.secondary == nil {
                    Text("No data available")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }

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
