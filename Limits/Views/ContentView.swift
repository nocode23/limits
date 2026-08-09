import SwiftUI

struct ContentView: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header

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
                    .placardStyle(size: 10, color: Theme.racingRedText)
            }
        }
        .padding(20)
        .frame(width: 420, alignment: .top)
        .background(Theme.carbonBlack)
        .preferredColorScheme(.dark)
        .sheet(isPresented: loginSheetBinding) {
            ClaudeLoginSheet(viewModel: viewModel)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("LIMITS")
                    .font(Theme.gaugeFont(size: 15))
                    .tracking(3)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                SettingsLink {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
            Rectangle()
                .fill(Theme.racingRed)
                .frame(height: 2)
        }
    }

    private var notConnectedView: some View {
        VStack(spacing: 14) {
            Text("NOT CONNECTED TO CLAUDE")
                .placardStyle()
            Button("CONNECT CLAUDE") {
                viewModel.startConnecting()
            }
            .buttonStyle(.telemetry)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let snapshot = viewModel.snapshot {
                UsageDisplay(style: viewModel.displayStyle, title: "SESSION · 5H", percent: snapshot.sessionPercent, startedAt: snapshot.sessionStartedAt, resetsAt: snapshot.sessionResetsAt)
                Divider().background(Theme.hairline)
                UsageDisplay(style: viewModel.displayStyle, title: "WEEKLY LIMIT", percent: snapshot.weeklyPercent, startedAt: snapshot.weeklyStartedAt, resetsAt: snapshot.weeklyResetsAt)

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
                .buttonStyle(.telemetry)
                Button("DISCONNECT") {
                    Task { await viewModel.disconnect() }
                }
                .buttonStyle(.telemetryDestructive)
            }
        }
    }

    private var loginSheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isShowingLogin },
            set: { viewModel.isShowingLogin = $0 }
        )
    }
}
