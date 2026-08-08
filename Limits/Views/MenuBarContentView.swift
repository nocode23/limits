import SwiftUI

struct MenuBarContentView: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Limits")
                .font(.headline)

            switch viewModel.connectionState {
            case .connecting:
                ProgressView()
                    .frame(maxWidth: .infinity)
            case .notConnected:
                notConnectedView
            case .connected:
                connectedView
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()

            HStack {
                Button("Obnovit") {
                    Task { await viewModel.fetchUsage() }
                }
                Spacer()
                SettingsLink()
                Button("Ukončit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding()
        .frame(width: 280)
        .sheet(isPresented: loginSheetBinding) {
            ClaudeLoginSheet(viewModel: viewModel)
        }
    }

    private var notConnectedView: some View {
        VStack(spacing: 8) {
            Text("Nepřipojeno k Claude účtu")
                .foregroundStyle(.secondary)
            Button("Připojit Claude") {
                viewModel.startConnecting()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let snapshot = viewModel.snapshot {
                UsageRow(title: "Session (5 h)", percent: snapshot.sessionPercent, resetsAt: snapshot.sessionResetsAt)
                UsageRow(title: "Týdenní limit", percent: snapshot.weeklyPercent, resetsAt: snapshot.weeklyResetsAt)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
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
