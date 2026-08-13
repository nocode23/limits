import Foundation
import Observation
import os

@Observable
@MainActor
final class UsageViewModel {
    private(set) var connectionState: ConnectionState = .connecting
    private(set) var snapshot: UsageSnapshot?
    private(set) var errorMessage: String?
    var isShowingLogin = false

    let claudeWebSession: ClaudeWebSession
    private let usageService: ClaudeUsageService
    private let notificationService: NotificationService
    private let settings: AppSettings
    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "UsageViewModel")

    // Task.cancel() is safe to call from any context; deinit itself is never
    // actor-isolated, so this property can't be MainActor-isolated either.
    @ObservationIgnored
    private nonisolated(unsafe) var pollingTask: Task<Void, Never>?
    private var connectTask: Task<Void, Never>?
    private var fetchTask: Task<Void, Never>?
    private var lastNotifiedSessionThreshold = 0
    private var lastNotifiedWeeklyThreshold = 0
    // The very first fetch after launch/restore only establishes a baseline —
    // otherwise relaunching the app while already past a threshold would
    // re-notify every time, even though nothing was actually just crossed.
    private var isRestoringSession = false

    init(settings: AppSettings, notificationService: NotificationService) {
        self.settings = settings
        self.notificationService = notificationService
        claudeWebSession = ClaudeWebSession(persistent: settings.rememberSignIns)
        usageService = ClaudeUsageService(session: claudeWebSession)
        Task {
            await restoreSession()
            await notificationService.requestAuthorizationIfNeeded()
        }
        startPolling()
        settings.onPollingIntervalChange { [weak self] in self?.startPolling() }
        settings.onRememberSignInsChange { [weak self] in
            Task { await self?.handleRememberSignInsChange() }
        }
    }

    deinit {
        pollingTask?.cancel()
    }

    /// The running WKWebView stays bound to whichever store it was created
    /// with, so this can't retroactively make an already-open session
    /// ephemeral — a fresh, ephemeral session only takes effect after the
    /// app restarts. What it can do immediately is stop leaving stale
    /// persisted cookies sitting on disk once the user's said not to.
    private func handleRememberSignInsChange() async {
        guard !settings.rememberSignIns else { return }
        await disconnect()
    }

    private func restoreSession() async {
        await claudeWebSession.removeLegacyWebsiteData()
        // Not gated on hasStoredCookies() first: WKHTTPCookieStore can
        // report an empty/stale list for a moment right after a persistent
        // WKWebsiteDataStore is created, before it's finished loading from
        // disk — that race would wrongly skip restoration here even though
        // a real session exists. The navigation below is authoritative
        // regardless of that timing, since WebKit's network layer reads the
        // on-disk cookies directly rather than through this bridge.
        guard await claudeWebSession.load(path: "/") else {
            connectionState = .notConnected
            errorMessage = "Couldn't reach claude.ai. Check your connection and try again."
            return
        }
        guard !claudeWebSession.isOnLoginPage else {
            connectionState = .notConnected
            return
        }
        // Cookies existing and the URL not being /login isn't proof of a
        // valid session by itself — only a successful usage fetch (below,
        // in performFetch) earns the .connected state.
        connectionState = .notConnected
        isRestoringSession = true
        await fetchUsage()
        isRestoringSession = false
    }

    func startConnecting() {
        isShowingLogin = true
        connectTask = Task {
            guard await claudeWebSession.load(path: "/login") else {
                guard !Task.isCancelled else { return }
                isShowingLogin = false
                errorMessage = "Couldn't reach claude.ai. Check your connection and try again."
                return
            }
            guard !Task.isCancelled else { return }
            await claudeWebSession.waitUntilAuthenticated()
            guard !Task.isCancelled else { return }
            isShowingLogin = false
            errorMessage = nil
            await fetchUsageAfterLogin()
        }
    }

    /// A same-page OAuth-style login (e.g. "Continue with Google") can land
    /// on the URL a beat before the SPA has actually settled, so a fetch
    /// right then can hit a transient error even though the session is
    /// valid — one retry after a short pause clears it up.
    private func fetchUsageAfterLogin() async {
        await fetchUsage()
        guard snapshot == nil else { return }
        try? await Task.sleep(for: .milliseconds(800))
        await fetchUsage()
    }

    func cancelConnecting() {
        // Closing the sheet must actually stop the pending login wait —
        // otherwise it lingers in the background and a later reconnect
        // attempt wakes it up believing login just succeeded.
        connectTask?.cancel()
        claudeWebSession.cancelPendingWaits()
        isShowingLogin = false
    }

    /// A manual refresh, a poll tick, and login-completion can all trigger a
    /// fetch around the same time. Superseding any fetch already in flight —
    /// and having it no-op on completion rather than write stale state —
    /// keeps only the most recent request able to touch `snapshot`.
    func fetchUsage() async {
        fetchTask?.cancel()
        let task = Task { await performFetch() }
        fetchTask = task
        await task.value
    }

    private func performFetch() async {
        do {
            let newSnapshot = try await usageService.fetchUsage()
            guard !Task.isCancelled else { return }
            // A usage fetch only succeeds against an authenticated session,
            // so this — not the cookie/URL heuristics above — is what earns
            // .connected.
            connectionState = .connected
            snapshot = newSnapshot
            errorMessage = nil
            await notifyIfThresholdCrossed(newSnapshot)
        } catch UsageServiceError.notAuthenticated {
            guard !Task.isCancelled else { return }
            connectionState = .notConnected
            snapshot = nil
            errorMessage = "Login expired, please sign in again."
        } catch let error as DecodingError {
            guard !Task.isCancelled else { return }
            logger.error("Usage response failed to decode: \(String(describing: error), privacy: .private)")
            errorMessage = "Claude's usage data looks different than expected — the app may need an update."
        } catch {
            guard !Task.isCancelled else { return }
            // `error`'s description can echo response content, so this stays
            // private rather than landing in the unredacted log.
            logger.error("Usage fetch failed: \(error, privacy: .private)")
            errorMessage = "Couldn't load usage data."
        }
    }

    func disconnect() async {
        fetchTask?.cancel()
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
        pollingTask = Task { [weak self] in
            while true {
                // Read through `self?` rather than a bound `guard let self`
                // so the task only holds a weak reference across the sleep —
                // a bound `self` would stay strongly retained for the whole
                // interval, defeating [weak self] and keeping this view
                // model alive independent of anything else referencing it.
                guard let intervalMinutes = self?.settings.pollingIntervalMinutes else { return }
                try? await Task.sleep(for: .seconds(intervalMinutes * 60))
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
        guard result.shouldNotify, !isRestoringSession else {
            return result.newThreshold
        }
        let suffix = Formatters.notificationResetSuffix(resetsAt)
        await notificationService.send(title: title, body: "\(percent)% used\(suffix)")
        return result.newThreshold
    }
}
