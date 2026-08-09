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

    var pollingIntervalMinutes: Double {
        didSet {
            guard pollingIntervalMinutes != oldValue else { return }
            UserDefaults.standard.set(pollingIntervalMinutes, forKey: Self.pollingIntervalKey)
            startPolling()
        }
    }

    var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            guard menuBarDisplayMode != oldValue else { return }
            UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: Self.menuBarDisplayModeKey)
        }
    }

    var displayStyle: DisplayStyle {
        didSet {
            guard displayStyle != oldValue else { return }
            UserDefaults.standard.set(displayStyle.rawValue, forKey: Self.displayStyleKey)
        }
    }

    let claudeWebSession = ClaudeWebSession()
    private let usageService: ClaudeUsageService
    private let notificationService = NotificationService()
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "UsageViewModel")

    private static let pollingIntervalKey = "pollingIntervalMinutes"
    private static let menuBarDisplayModeKey = "menuBarDisplayMode"
    private static let displayStyleKey = "displayStyle"
    // Task.cancel() is safe to call from any context; deinit itself is never
    // actor-isolated, so this property can't be MainActor-isolated either.
    private nonisolated(unsafe) var pollingTask: Task<Void, Never>?
    private var connectTask: Task<Void, Never>?
    private var lastNotifiedSessionThreshold = 0
    private var lastNotifiedWeeklyThreshold = 0

    init() {
        usageService = ClaudeUsageService(session: claudeWebSession)
        let storedInterval = UserDefaults.standard.double(forKey: Self.pollingIntervalKey)
        pollingIntervalMinutes = storedInterval > 0 ? storedInterval : 5
        let storedMode = UserDefaults.standard.string(forKey: Self.menuBarDisplayModeKey)
        menuBarDisplayMode = storedMode.flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .session
        let storedStyle = UserDefaults.standard.string(forKey: Self.displayStyleKey)
        displayStyle = storedStyle.flatMap(DisplayStyle.init(rawValue:)) ?? .hud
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
        connectTask = Task {
            await claudeWebSession.load(path: "/login")
            guard !Task.isCancelled else { return }
            await claudeWebSession.waitUntilAuthenticated()
            guard !Task.isCancelled else { return }
            isShowingLogin = false
            connectionState = .connected
            errorMessage = nil
            await fetchUsage()
        }
    }

    func cancelConnecting() {
        // Closing the sheet must actually stop the pending login wait —
        // otherwise it lingers in the background and a later reconnect
        // attempt wakes it up believing login just succeeded.
        connectTask?.cancel()
        claudeWebSession.cancelPendingWaits()
        isShowingLogin = false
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
        await claudeWebSession.disconnect()
        usageService.invalidateCachedOrganization()
        connectionState = .notConnected
        snapshot = nil
        errorMessage = nil
        lastNotifiedSessionThreshold = 0
        lastNotifiedWeeklyThreshold = 0
    }

    private func startPolling() {
        pollingTask?.cancel()
        let intervalSeconds = pollingIntervalMinutes * 60
        pollingTask = Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(intervalSeconds))
                if Task.isCancelled { return }
                guard let self else { return }
                if self.connectionState == .connected {
                    await self.fetchUsage()
                }
            }
        }
    }

    private func notifyIfThresholdCrossed(_ snapshot: UsageSnapshot) async {
        if let percent = snapshot.sessionPercent {
            lastNotifiedSessionThreshold = await notifyIfNeeded(
                percent: percent,
                lastThreshold: lastNotifiedSessionThreshold,
                title: "Claude — 5h limit",
                resetsAt: snapshot.sessionResetsAt
            )
        }
        if let percent = snapshot.weeklyPercent {
            lastNotifiedWeeklyThreshold = await notifyIfNeeded(
                percent: percent,
                lastThreshold: lastNotifiedWeeklyThreshold,
                title: "Claude — weekly limit",
                resetsAt: snapshot.weeklyResetsAt
            )
        }
    }

    private func notifyIfNeeded(
        percent: Int,
        lastThreshold: Int,
        title: String,
        resetsAt: Date?
    ) async -> Int {
        let result = NotificationThreshold.evaluate(percent: percent, lastThreshold: lastThreshold)
        guard result.shouldNotify else {
            return result.newThreshold
        }
        await notificationService.send(title: title, body: "\(percent)% used\(resetSuffix(resetsAt))")
        return result.newThreshold
    }

    private func resetSuffix(_ date: Date?) -> String {
        guard let date else { return "" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        return ", reset " + formatter.localizedString(for: date, relativeTo: Date())
    }
}
