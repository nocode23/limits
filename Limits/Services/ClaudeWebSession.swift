import Foundation
import WebKit
import os

enum ClaudeWebSessionError: Error {
    case invalidResult
    case timeout
}

/// Owns a single, persistent WKWebView backed by a Claude-specific website
/// data store (not the store shared with `ChatGPTWebSession`), so claude.ai's
/// own session survives app relaunches exactly the way it would in a real
/// browser — no separate cookie storage of our own — without either
/// provider's cookies being reachable from the other's web view.
///
/// All authenticated requests are executed as `fetch()` calls inside this web
/// view's own JS context rather than a separate URLSession: claude.ai rejects
/// requests that merely carry copied cookie values (session validation ties to
/// more than the cookie itself), but accepts requests made from the real
/// browser engine that established the session.
@MainActor
final class ClaudeWebSession: NSObject {
    let webView: WKWebView

    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ClaudeWebSession")
    private var navigationContinuation: CheckedContinuation<Bool, Never>?
    private var loginObservation: NSKeyValueObservation?
    private var loginContinuation: CheckedContinuation<Void, Never>?
    private var loginTimeoutTask: Task<Void, Never>?

    private static let navigationTimeout: Duration = .seconds(20)
    private static let fetchTimeout: Duration = .seconds(20)
    private static let authenticationTimeout: Duration = .seconds(600)
    /// A dedicated content world keeps the injected fetch script's JS
    /// globals (`fetch`, `JSON`, ...) isolated from whatever claude.ai's own
    /// page scripts do — running in `.page` would let a compromised or
    /// malicious page script shadow those globals and intercept the
    /// credential-bearing request.
    private static let contentWorld = WKContentWorld.world(name: "com.nocode23.Limits.Claude")
    private static let persistentStoreIdentifier = UUID(uuidString: "36F3F671-822F-4EEB-B1D4-CEB4B63D11A7")!
    /// Hosts the login flow is allowed to navigate to. claude.ai's SSO
    /// buttons ("Continue with Google") redirect off-domain before
    /// returning, so this can't be just claude.ai itself — but it must stay
    /// a closed list, since the webview otherwise has no chrome or address
    /// bar to warn the user if a redirect lands somewhere untrusted.
    private static let allowedAuthenticationDomains = [
        "claude.ai", "anthropic.com", "workos.com",
        "google.com", "googleusercontent.com",
        "apple.com", "microsoft.com", "microsoftonline.com", "live.com"
    ]

    /// `persistent: false` (the user's "remember sign-ins" setting turned
    /// off) keeps cookies in memory only, via `.nonPersistent()` — nothing
    /// is written to disk, and the session is gone as soon as this WKWebView
    /// is deallocated.
    init(persistent: Bool = true) {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = persistent
            ? WKWebsiteDataStore(forIdentifier: Self.persistentStoreIdentifier)
            : .nonPersistent()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.isInspectable = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
    }

    /// True while still mid-login — either on claude.ai's own /login path,
    /// or on a different host entirely (SSO providers like "Continue with
    /// Google" redirect off-domain before returning to claude.ai).
    var isOnLoginPage: Bool {
        guard let url = webView.url else { return true }
        return url.host != "claude.ai" || url.path.hasPrefix("/login")
    }

    func hasStoredCookies() async -> Bool {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
        return cookies.contains { Self.belongsToDomain($0.domain, expected: "claude.ai") }
    }

    /// Removes any session left behind in the store shared by all providers
    /// before this class moved to a per-provider identified store. Keeping
    /// that legacy copy around only adds exposure for no benefit.
    func removeLegacyWebsiteData() async {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        let legacyRecords = records.filter {
            Self.belongsToDomain($0.displayName.lowercased(), expected: "claude.ai")
        }
        await dataStore.removeData(ofTypes: types, for: legacyRecords)
    }

    /// Loads a claude.ai path and waits for the navigation to settle.
    /// If the account isn't authenticated, claude.ai itself redirects to /login.
    /// Returns `false` if the navigation doesn't settle within the timeout
    /// (e.g. DNS or WebKit is stuck) rather than waiting forever.
    @discardableResult
    func load(path: String) async -> Bool {
        guard let url = URL(string: "https://claude.ai\(path)") else { return false }
        // A second overlapping call would otherwise silently overwrite the
        // continuation below, leaving the first caller's Task hung forever.
        resumeStaleNavigationWait()
        let didFinish = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            navigationContinuation = continuation
            webView.load(URLRequest(url: url))
            scheduleNavigationTimeout()
        }
        if !didFinish {
            logger.error("Navigation timed out")
        }
        return didFinish
    }

    private func resumeStaleNavigationWait() {
        navigationContinuation?.resume(returning: true)
        navigationContinuation = nil
    }

    private func scheduleNavigationTimeout() {
        Task { [weak self] in
            try? await Task.sleep(for: Self.navigationTimeout)
            guard let self, let continuation = self.navigationContinuation else { return }
            self.navigationContinuation = nil
            continuation.resume(returning: false)
        }
    }

    /// Unblocks any `load(path:)` / `waitUntilAuthenticated()` currently
    /// awaited by a Task the caller is about to cancel (e.g. the user closed
    /// the login sheet). Callers must check `Task.isCancelled` after their
    /// `await` returns — this only makes the suspension end, it does not by
    /// itself mean authentication succeeded.
    func cancelPendingWaits() {
        navigationContinuation?.resume(returning: false)
        navigationContinuation = nil
        loginTimeoutTask?.cancel()
        loginTimeoutTask = nil
        loginObservation = nil
        loginContinuation?.resume()
        loginContinuation = nil
    }

    /// claude.ai is a single-page app: after a successful login it routes
    /// client-side (History API), which never fires a `didFinish` navigation.
    /// Observing `url` via KVO catches that transition too.
    ///
    /// Bounded by a hard timeout independent of the UI: without it, a login
    /// sheet left open on a stuck page would wait forever, since the only
    /// other way out is the user dismissing the sheet themselves.
    func waitUntilAuthenticated() async {
        if !isOnLoginPage { return }
        // Same re-entrancy concern as `load(path:)` — supersede any wait
        // still pending rather than silently orphaning it.
        loginTimeoutTask?.cancel()
        loginTimeoutTask = nil
        loginContinuation?.resume()
        loginContinuation = nil
        loginObservation = nil

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            loginContinuation = continuation
            loginTimeoutTask = Task { [weak self] in
                try? await Task.sleep(for: Self.authenticationTimeout)
                guard !Task.isCancelled, let self, self.loginContinuation != nil else { return }
                self.logger.error("Authentication timed out")
                self.loginObservation = nil
                let pending = self.loginContinuation
                self.loginContinuation = nil
                self.loginTimeoutTask = nil
                pending?.resume()
            }
            // WKWebView only ever mutates its own properties on the main thread,
            // so it's safe to assert isolation here rather than hop through a Task.
            loginObservation = webView.observe(\.url, options: [.new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    guard let self, self.loginContinuation != nil else { return }
                    guard !self.isOnLoginPage else { return }
                    self.loginTimeoutTask?.cancel()
                    self.loginTimeoutTask = nil
                    self.loginObservation = nil
                    let pending = self.loginContinuation
                    self.loginContinuation = nil
                    pending?.resume()
                }
            }
        }
    }

    func fetchJSON(urlString: String) async throws -> (status: Int, data: Data) {
        // `evaluateJavaScript` never awaits a returned Promise — it hands back
        // the Promise object itself, which fails to bridge ("unsupported type").
        // `callAsyncJavaScript` is the API actually designed to await async JS.
        let functionBody = try makeFetchFunctionBody(urlString: urlString)
        let jsonString = try await fetchJSONString(functionBody: functionBody)
        guard let envelopeData = jsonString.data(using: .utf8) else {
            throw ClaudeWebSessionError.invalidResult
        }
        let envelope = try JSONDecoder().decode(FetchEnvelope.self, from: envelopeData)
        guard let bodyData = envelope.body.data(using: .utf8) else {
            throw ClaudeWebSessionError.invalidResult
        }
        return (envelope.status, bodyData)
    }

    /// Races the JS fetch against a timeout. `callAsyncJavaScript` isn't
    /// itself cancellable, so a timed-out call keeps running in the
    /// background — harmless, since `didRespond` makes it a no-op once the
    /// continuation has already been resumed.
    private func fetchJSONString(functionBody: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            var didRespond = false
            Task {
                do {
                    let value = try await webView.callAsyncJavaScript(functionBody, contentWorld: Self.contentWorld)
                    guard !didRespond else { return }
                    didRespond = true
                    if let string = value as? String {
                        continuation.resume(returning: string)
                    } else {
                        continuation.resume(throwing: ClaudeWebSessionError.invalidResult)
                    }
                } catch {
                    guard !didRespond else { return }
                    didRespond = true
                    continuation.resume(throwing: error)
                }
            }
            Task {
                try? await Task.sleep(for: Self.fetchTimeout)
                guard !didRespond else { return }
                didRespond = true
                logger.error("Usage fetch timed out")
                continuation.resume(throwing: ClaudeWebSessionError.timeout)
            }
        }
    }

    func disconnect() async {
        // Clearing website data (cookies, service workers, caches...) while
        // claude.ai is still the webView's live document leaves it in a
        // broken state for the rest of the app's lifetime, since this same
        // WKWebView instance is reused for every later login attempt. Blank
        // the page out first so nothing is still "running" against the data
        // we're about to delete.
        await loadBlank()

        let dataStore = webView.configuration.websiteDataStore
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        let claudeRecords = records.filter {
            Self.belongsToDomain($0.displayName.lowercased(), expected: "claude.ai")
        }
        await dataStore.removeData(ofTypes: types, for: claudeRecords)
        logger.info("Cleared \(claudeRecords.count, privacy: .public) claude.ai website data records")
    }

    private func loadBlank() async {
        resumeStaleNavigationWait()
        _ = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            navigationContinuation = continuation
            webView.loadHTMLString("", baseURL: nil)
        }
    }

    /// JSON-encodes the URL before splicing it into the script so server-supplied
    /// strings (e.g. an organization id) can never break out of the JS string literal.
    /// Returns the *body* of an async function, for use with `callAsyncJavaScript`.
    private func makeFetchFunctionBody(urlString: String) throws -> String {
        let encoded = try JSONSerialization.data(withJSONObject: [urlString])
        guard let arrayLiteral = String(data: encoded, encoding: .utf8) else {
            throw ClaudeWebSessionError.invalidResult
        }
        var urlLiteral = arrayLiteral
        urlLiteral.removeFirst()
        urlLiteral.removeLast()
        return """
        const response = await fetch(\(urlLiteral), { credentials: 'include' });
        const text = await response.text();
        return JSON.stringify({ status: response.status, body: text });
        """
    }

    private struct FetchEnvelope: Decodable {
        let status: Int
        let body: String
    }

    /// Suffix-safe domain match — `domain.contains("claude.ai")` would also
    /// match an attacker-controlled host like `claude.ai.evil.test`.
    static func belongsToDomain(_ domain: String, expected: String) -> Bool {
        let normalized = domain.hasPrefix(".") ? String(domain.dropFirst()) : domain
        return normalized == expected || normalized.hasSuffix(".\(expected)")
    }
}

extension ClaudeWebSession: WKNavigationDelegate {
    /// The login webview has no chrome or address bar, so nothing else stops
    /// a redirect (compromised ad, malicious iframe, open redirect) from
    /// carrying the user to an untrusted domain inside what looks like the
    /// claude.ai sign-in flow.
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction
    ) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        if url.scheme == "about" { return .allow }
        guard url.scheme == "https", let host = url.host?.lowercased() else {
            logger.error("Blocked non-HTTPS authentication navigation")
            return .cancel
        }
        guard Self.allowedAuthenticationDomains.contains(where: {
            Self.belongsToDomain(host, expected: $0)
        }) else {
            logger.error("Blocked authentication navigation to an untrusted domain: \(host, privacy: .private)")
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        navigationContinuation?.resume(returning: true)
        navigationContinuation = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        logger.error("Navigation failed: \(error.localizedDescription, privacy: .public)")
        navigationContinuation?.resume(returning: true)
        navigationContinuation = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        logger.error("Provisional navigation failed: \(error.localizedDescription, privacy: .public)")
        navigationContinuation?.resume(returning: true)
        navigationContinuation = nil
    }
}

extension ClaudeWebSession: WKUIDelegate {
    /// SSO popups (`window.open`) would otherwise open a second, chrome-less
    /// WKWebView with none of the delegate/domain protection above. Loading
    /// the request in the existing view instead keeps every navigation
    /// subject to `decidePolicyFor`.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
