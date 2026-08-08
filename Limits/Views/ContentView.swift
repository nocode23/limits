import SwiftUI

struct ContentView: View {
    @State private var viewModel = UsageViewModel()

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
            loginSheet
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
                usageRow(title: "Aktuální session (5 h)", percent: snapshot.sessionPercent, resetsAt: snapshot.sessionResetsAt)
                usageRow(title: "Týdenní limit", percent: snapshot.weeklyPercent, resetsAt: snapshot.weeklyResetsAt)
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

    private func usageRow(title: String, percent: Int?, resetsAt: Date?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline)
                .bold()
            if let percent {
                ProgressView(value: Double(percent), total: 100)
                HStack {
                    Text("\(percent) % využito")
                    Spacer()
                    if let resetsAt {
                        HStack(spacing: 4) {
                            Text("reset")
                            Text(resetsAt, style: .relative)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("Data nejsou k dispozici")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var loginSheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isShowingLogin },
            set: { viewModel.isShowingLogin = $0 }
        )
    }

    private var loginSheet: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Přihlášení do Claude")
                    .font(.headline)
                Spacer()
                Button("Zrušit") {
                    viewModel.cancelConnecting()
                }
            }
            .padding()

            ClaudeWebView(webView: viewModel.claudeWebSession.webView)
        }
        .frame(width: 480, height: 640)
    }
}

#Preview {
    ContentView()
}
