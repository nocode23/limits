import SwiftUI

@main
struct LimitsApp: App {
    @State private var settings: AppSettings
    @State private var claudeViewModel: UsageViewModel
    @State private var chatGPTViewModel: ChatGPTViewModel

    init() {
        let settings = AppSettings()
        _settings = State(initialValue: settings)
        _claudeViewModel = State(initialValue: UsageViewModel(settings: settings))
        _chatGPTViewModel = State(initialValue: ChatGPTViewModel(settings: settings))
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuBarContentView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        } label: {
            MenuBarLabelView(settings: settings, viewModel: claudeViewModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        }
    }
}
