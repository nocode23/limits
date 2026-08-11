import SwiftUI

@main
struct LimitsApp: App {
    @State private var settings: AppSettings
    @State private var claudeViewModel: UsageViewModel
    @State private var chatGPTViewModel: ChatGPTViewModel

    init() {
        let settings = AppSettings()
        _settings = State(initialValue: settings)
        // Shared so both providers' view models don't each install their own
        // UNUserNotificationCenter.delegate and race on requesting authorization.
        let notificationService = NotificationService()
        _claudeViewModel = State(initialValue: UsageViewModel(settings: settings, notificationService: notificationService))
        _chatGPTViewModel = State(initialValue: ChatGPTViewModel(settings: settings, notificationService: notificationService))
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            MenuBarContentView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        } label: {
            MenuBarLabelView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(settings: settings, claudeViewModel: claudeViewModel, chatGPTViewModel: chatGPTViewModel)
        }
    }
}
