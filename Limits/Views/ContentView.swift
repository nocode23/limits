import SwiftUI

struct ContentView: View {
    let settings: AppSettings
    let claudeViewModel: UsageViewModel
    let chatGPTViewModel: ChatGPTViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            ClaudeAccountSection(viewModel: claudeViewModel, displayStyle: settings.displayStyle)
            Divider().background(Theme.hairline)
            ChatGPTAccountSection(viewModel: chatGPTViewModel, displayStyle: settings.displayStyle)
        }
        .padding(20)
        .frame(width: 420, alignment: .top)
        .background(Theme.carbonBlack)
        .preferredColorScheme(.dark)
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
}
