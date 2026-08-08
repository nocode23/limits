import SwiftUI

struct ContentView: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Limits")
                .font(.title2)
                .bold()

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
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding()
        .frame(minWidth: 360, minHeight: 300, alignment: .top)
        .sheet(isPresented: loginSheetBinding) {
            ClaudeLoginSheet(viewModel: viewModel)
        }
    }

    private var notConnectedView: some View {
        VStack(spacing: 12) {
            Text("Appka není propojená s tvým Claude účtem.")
                .multilineTextAlignment(.center)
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
                UsageRow(title: "Aktuální session (5 h)", percent: snapshot.sessionPercent, resetsAt: snapshot.sessionResetsAt)
                UsageRow(title: "Týdenní limit", percent: snapshot.weeklyPercent, resetsAt: snapshot.weeklyResetsAt)
                HStack {
                    Text("Aktualizováno")
                    Text(snapshot.fetchedAt, style: .relative)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }

            HStack {
                Button("Obnovit") {
                    Task { await viewModel.fetchUsage() }
                }
                Button("Odpojit", role: .destructive) {
                    Task { await viewModel.disconnect() }
                }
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

#Preview {
    ContentView(viewModel: UsageViewModel())
}
