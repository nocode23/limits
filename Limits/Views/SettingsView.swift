import SwiftUI

struct SettingsView: View {
    let viewModel: UsageViewModel

    var body: some View {
        Form {
            Section("Aktualizace") {
                Stepper(value: pollingIntervalBinding, in: 1...60, step: 1) {
                    Text("Interval kontroly: \(Int(viewModel.pollingIntervalMinutes)) min")
                }
            }

            Section("Účet") {
                switch viewModel.connectionState {
                case .connected:
                    Button("Odpojit účet", role: .destructive) {
                        Task { await viewModel.disconnect() }
                    }
                case .notConnected:
                    Text("Nepřipojeno")
                        .foregroundStyle(.secondary)
                case .connecting:
                    Text("Připojování…")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(width: 360)
    }

    private var pollingIntervalBinding: Binding<Double> {
        Binding(
            get: { viewModel.pollingIntervalMinutes },
            set: { viewModel.pollingIntervalMinutes = $0 }
        )
    }
}
