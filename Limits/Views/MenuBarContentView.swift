import AppKit
import SwiftUI

struct MenuBarContentView: View {
    let settings: AppSettings
    let claudeViewModel: UsageViewModel
    let chatGPTViewModel: ChatGPTViewModel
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
                .accessibilityLabel("Settings")
            }
            Rectangle()
                .fill(Theme.racingRed)
                .frame(height: 2)

            ClaudeAccountSection(
                viewModel: claudeViewModel,
                displayStyle: settings.displayStyle,
                onConnect: showMainWindow
            )
            Divider().background(Theme.hairline)
            ChatGPTAccountSection(
                viewModel: chatGPTViewModel,
                displayStyle: settings.displayStyle,
                onConnect: showMainWindow
            )

            Divider().background(Theme.hairline)

            HStack {
                Spacer()
                Button("QUIT") {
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

    private func showMainWindow() {
        // Regular titled windows only — excludes the MenuBarExtra's own
        // borderless popover, which is also in NSApp.windows.
        // `openWindow(id:)` doesn't reliably reuse an existing window here,
        // so only fall back to it when none is open yet.
        if let window = NSApp.windows.first(where: { $0.styleMask.contains(.titled) }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
        NSApp.activate(ignoringOtherApps: true)
    }
}
