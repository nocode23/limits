import Foundation
import Observation
import os

@Observable
@MainActor
final class UsageViewModel {
    enum ConnectionState {
        case notConnected
        case connecting
        case connected
    }

    private(set) var connectionState: ConnectionState = .connecting
    private(set) var snapshot: UsageSnapshot?
    private(set) var errorMessage: String?
    var isShowingLogin = false

    let claudeWebSession = ClaudeWebSession()
    private let usageService: ClaudeUsageService
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "UsageViewModel")

    init() {
        usageService = ClaudeUsageService(session: claudeWebSession)
        Task { await restoreSession() }
    }

    private func restoreSession() async {
        guard await claudeWebSession.hasStoredCookies() else {
            connectionState = .notConnected
            return
        }
        await claudeWebSession.load(path: "/")
        guard !claudeWebSession.isOnLoginPage else {
            connectionState = .notConnected
            return
        }
        connectionState = .connected
        await fetchUsage()
    }

    func startConnecting() {
        isShowingLogin = true
        Task {
            await claudeWebSession.load(path: "/login")
            await claudeWebSession.waitUntilAuthenticated()
            isShowingLogin = false
            connectionState = .connected
            errorMessage = nil
            await fetchUsage()
        }
    }

    func cancelConnecting() {
        isShowingLogin = false
    }

    func fetchUsage() async {
        do {
            snapshot = try await usageService.fetchUsage()
            errorMessage = nil
        } catch UsageServiceError.notAuthenticated {
            connectionState = .notConnected
            snapshot = nil
            errorMessage = "Přihlášení vypršelo, přihlas se prosím znovu."
        } catch {
            logger.error("Usage fetch failed: \(error, privacy: .public)")
            errorMessage = "Nepodařilo se načíst data o limitech."
        }
    }

    func disconnect() async {
        await claudeWebSession.disconnect()
        connectionState = .notConnected
        snapshot = nil
        errorMessage = nil
    }
}
