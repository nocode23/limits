import Foundation
import Observation
import os

@Observable
@MainActor
final class ChatGPTViewModel {
    private(set) var connectionState: ConnectionState = .connecting
    private(set) var snapshot: ChatGPTUsageSnapshot?
    private(set) var errorMessage: String?
    var isShowingLogin = false

    let chatGPTWebSession = ChatGPTWebSession()
    private let usageService: ChatGPTUsageService
    private let notificationService = NotificationService()
    private let settings: AppSettings
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ChatGPTViewModel")

    private nonisolated(unsafe) var pollingTask: Task<Void, Never>?
    private var connectTask: Task<Void, Never>?
    private var lastNotifiedPrimaryThreshold = 0
    private var lastNotifiedSecondaryThreshold = 0

    init(settings: AppSettings) {
        self.settings = settings
        usageService = ChatGPTUsageService(session: chatGPTWebSession)
        Task {
            await restoreSession()
            await notificationService.requestAuthorizationIfNeeded()
        }
        startPolling()
    }

    deinit {
        pollingTask?.cancel()
    }

    private func restoreSession() async {
        guard await chatGPTWebSession.hasStoredCookies() else {
            connectionState = .notConnected
            return
        }
        await chatGPTWebSession.load(path: "/")
        guard !chatGPTWebSession.isOnLoginPage else {
            connectionState = .notConnected
            return
        }
        connectionState = .connected
        await fetchUsage()
    }

    func startConnecting() {
        isShowingLogin = true
        connectTask = Task {
            await chatGPTWebSession.load(path: "/auth/login")
            guard !Task.isCancelled else { return }
            await chatGPTWebSession.waitUntilAuthenticated()
            guard !Task.isCancelled else { return }
            isShowingLogin = false
            connectionState = .connected
            errorMessage = nil
            await fetchUsageAfterLogin()
        }
    }

    func cancelConnecting() {
        connectTask?.cancel()
        chatGPTWebSession.cancelPendingWaits()
        isShowingLogin = false
    }

    /// The OAuth callback can land on chatgpt.com's URL a beat before the
    /// SPA has actually finished settling into it, so a fetch right then can
    /// hit a transient JS error even though the session is valid — one retry
    /// after a short pause clears it up.
    private func fetchUsageAfterLogin() async {
        await fetchUsage()
        guard snapshot == nil else { return }
        try? await Task.sleep(for: .milliseconds(800))
        await fetchUsage()
    }

    func fetchUsage() async {
        do {
            let newSnapshot = try await usageService.fetchUsage()
            snapshot = newSnapshot
            errorMessage = nil
            await notifyIfThresholdCrossed(newSnapshot)
        } catch UsageServiceError.notAuthenticated {
            connectionState = .notConnected
            snapshot = nil
            errorMessage = "Login expired, please sign in again."
        } catch {
            logger.error("Usage fetch failed: \(error, privacy: .public)")
            errorMessage = "Couldn't load usage data."
        }
    }

    func disconnect() async {
        await chatGPTWebSession.disconnect()
        connectionState = .notConnected
        snapshot = nil
        errorMessage = nil
        lastNotifiedPrimaryThreshold = 0
        lastNotifiedSecondaryThreshold = 0
    }

    private func startPolling() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while true {
                guard let self else { return }
                let intervalSeconds = self.settings.pollingIntervalMinutes * 60
                try? await Task.sleep(for: .seconds(intervalSeconds))
                if Task.isCancelled { return }
                if self.connectionState == .connected {
                    await self.fetchUsage()
                }
            }
        }
    }

    private func notifyIfThresholdCrossed(_ snapshot: ChatGPTUsageSnapshot) async {
        if let window = snapshot.primary {
            lastNotifiedPrimaryThreshold = await notifyIfNeeded(
                window: window,
                lastThreshold: lastNotifiedPrimaryThreshold
            )
        }
        if let window = snapshot.secondary {
            lastNotifiedSecondaryThreshold = await notifyIfNeeded(
                window: window,
                lastThreshold: lastNotifiedSecondaryThreshold
            )
        }
    }

    private func notifyIfNeeded(window: ChatGPTUsageSnapshot.Window, lastThreshold: Int) async -> Int {
        let result = NotificationThreshold.evaluate(percent: window.percent, lastThreshold: lastThreshold)
        guard result.shouldNotify else {
            return result.newThreshold
        }
        let suffix = Formatters.notificationResetSuffix(window.resetsAt)
        await notificationService.send(
            title: "ChatGPT — \(window.label.localizedLowercase)",
            body: "\(window.percent)% used\(suffix)"
        )
        return result.newThreshold
    }
}
