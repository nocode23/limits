import Foundation
import WebKit
import os

enum ChatGPTWebSessionError: Error {
    case invalidResult
    case timeout
}

/// Owns a single, persistent WKWebView for chatgpt.com, backed by a
/// ChatGPT-specific website data store (not the store shared with
/// `ClaudeWebSession`) — same approach as `ClaudeWebSession`, but
/// chatgpt.com's backend API authenticates with a bearer access token rather
/// than cookies alone. That token is fetched from `/api/auth/session`, which
/// OpenAI's own response explicitly warns is as sensitive as a password.
/// Both the token fetch and its use happen inside a single
/// `callAsyncJavaScript` call, so the raw token only ever exists inside the
/// web view's JS context — it never crosses into Swift code and is never
/// persisted anywhere.
@MainActor
final class ChatGPTWebSession: NSObject {
    let webView: WKWebView

    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ChatGPTWebSession")
    private var navigationContinuation: CheckedContinuation<Bool, Never>?
    private var loginObservation: NSKeyValueObservation?
    private var loginContinuation: CheckedContinuation<Void, Never>?
    private var loginTimeoutTask: Task<Void, Never>?

    private static let navigationTimeout: Duration = .seconds(20)
    private static let fetchTimeout: Duration = .seconds(20)
    private static let authenticationTimeout: Duration = .seconds(600)
    /// A dedicated content world keeps the injected fetch script's JS
    /// globals isolated from whatever chatgpt.com's own page scripts do —
    /// running in `.page` would let a compromised or malicious page script
    /// shadow those globals and intercept the bearer-token-bearing request.
    private static let contentWorld = WKContentWorld.world(name: "com.nocode23.Limits.ChatGPT")
    private static let persistentStoreIdentifier = UUID(uuidString: "C7DF6C8E-1209-45C2-92C4-AF0DCA2A0E31")!
    /// Hosts the login flow is allowed to navigate to. chatgpt.com's SSO and
    /// email-code flows redirect off-domain (e.g. to auth.openai.com) before
    /// returning, so this can't be just chatgpt.com itself — but it must
    /// stay a closed list, since the webview otherwise has no chrome or
    /// address bar to warn the user if a redirect lands somewhere untrusted.
    private static let allowedAuthenticationDomains = [
        "chatgpt.com", "openai.com", "auth0.com",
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

    /// True while still mid-login: on chatgpt.com's own /auth page, on its
    /// /api/auth/* callback routes (NextAuth's OAuth code exchange —
    /// transient, and 401s if queried mid-flight), or on a different host
    /// entirely (email-code/SSO redirects off-domain, e.g. to
    /// auth.openai.com, before returning to chatgpt.com).
    var isOnLoginPage: Bool {
        guard let url = webView.url else { return true }
        if url.host != "chatgpt.com" { return true }
        return url.path.hasPrefix("/auth") || url.path.hasPrefix("/api/auth")
    }

    func hasStoredCookies() async -> Bool {
        let cookies = await webView.configuration.websiteDataStore.httpCookieStore.allCookies()
        return cookies.contains { Self.belongsToDomain($0.domain, expected: "chatgpt.com") }
    }

    /// Removes any session left behind in the store shared by all providers
    /// before this class moved to a per-provider identified store. Keeping
    /// that legacy copy around only adds exposure for no benefit.
    func removeLegacyWebsiteData() async {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        let legacyRecords = records.filter {
            let name = $0.displayName.lowercased()
            return Self.belongsToDomain(name, expected: "chatgpt.com")
                || Self.belongsToDomain(name, expected: "openai.com")
        }
        await dataStore.removeData(ofTypes: types, for: legacyRecords)
    }

    /// Loads a chatgpt.com path and waits for the navigation to settle.
    /// If the account isn't authenticated, chatgpt.com itself redirects to
    /// /auth/login. Returns `false` if the navigation doesn't settle within
    /// the timeout (e.g. DNS or WebKit is stuck) rather than waiting forever.
    @discardableResult
    func load(path: String) async -> Bool {
        guard let url = URL(string: "https://chatgpt.com\(path)") else { return false }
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
    /// awaited by a Task the caller is about to cancel.
    func cancelPendingWaits() {
        navigationContinuation?.resume(returning: false)
        navigationContinuation = nil
        loginTimeoutTask?.cancel()
        loginTimeoutTask = nil
        loginObservation = nil
        loginContinuation?.resume()
        loginContinuation = nil
    }

    /// chatgpt.com is a single-page app: after a successful login it routes
    /// client-side, which never fires a `didFinish` navigation. Observing
    /// `url` via KVO catches that transition too.
    ///
    /// Bounded by a hard timeout independent of the UI: without it, a login
    /// sheet left open on a stuck page would wait forever, since the only
    /// other way out is the user dismissing the sheet themselves.
    func waitUntilAuthenticated() async {
        if !isOnLoginPage { return }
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

    /// Fetches `backend-api` JSON, attaching the bearer token obtained from
    /// `/api/auth/session` — both steps run as one script, so the token
    /// never leaves the web view's JS context.
    func fetchAuthorizedJSON(path: String) async throws -> (status: Int, data: Data) {
        let functionBody = try makeFetchFunctionBody(path: path)
        let jsonString = try await fetchJSONString(functionBody: functionBody)
        guard let envelopeData = jsonString.data(using: .utf8) else {
            throw ChatGPTWebSessionError.invalidResult
        }
        let envelope = try JSONDecoder().decode(FetchEnvelope.self, from: envelopeData)
        guard let bodyData = envelope.body.data(using: .utf8) else {
            throw ChatGPTWebSessionError.invalidResult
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
                        continuation.resume(throwing: ChatGPTWebSessionError.invalidResult)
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
                continuation.resume(throwing: ChatGPTWebSessionError.timeout)
            }
        }
    }

    func disconnect() async {
        // Same reasoning as ClaudeWebSession: clear website data only after
        // navigating away, so nothing is still "running" against the data
        // we're about to delete.
        await loadBlank()

        let dataStore = webView.configuration.websiteDataStore
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataStore.dataRecords(ofTypes: types)
        let chatGPTRecords = records.filter {
            let name = $0.displayName.lowercased()
            return Self.belongsToDomain(name, expected: "chatgpt.com")
                || Self.belongsToDomain(name, expected: "openai.com")
        }
        await dataStore.removeData(ofTypes: types, for: chatGPTRecords)
        logger.info("Cleared \(chatGPTRecords.count, privacy: .public) chatgpt.com website data records")
    }

    private func loadBlank() async {
        resumeStaleNavigationWait()
        _ = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            navigationContinuation = continuation
            webView.loadHTMLString("", baseURL: nil)
        }
    }

    /// JSON-encodes the path before splicing it into the script, and reads
    /// the access token fresh on every call — it's short-lived, so it's
    /// fetched right before use rather than cached.
    private func makeFetchFunctionBody(path: String) throws -> String {
        let encoded = try JSONSerialization.data(withJSONObject: [path])
        guard let arrayLiteral = String(data: encoded, encoding: .utf8) else {
            throw ChatGPTWebSessionError.invalidResult
        }
        var pathLiteral = arrayLiteral
        pathLiteral.removeFirst()
        pathLiteral.removeLast()
        return """
        const session = await fetch('/api/auth/session', { credentials: 'include' }).then(r => r.json());
        const token = session.accessToken;
        if (!token) {
            return JSON.stringify({ status: 401, body: '{}' });
        }
        const response = await fetch(\(pathLiteral), {
            credentials: 'include',
            headers: { Authorization: 'Bearer ' + token }
        });
        const text = await response.text();
        return JSON.stringify({ status: response.status, body: text });
        """
    }

    private struct FetchEnvelope: Decodable {
        let status: Int
        let body: String
    }

    /// Suffix-safe domain match — `domain.contains("chatgpt.com")` would
    /// also match an attacker-controlled host like `chatgpt.com.evil.test`.
    static func belongsToDomain(_ domain: String, expected: String) -> Bool {
        let normalized = domain.hasPrefix(".") ? String(domain.dropFirst()) : domain
        return normalized == expected || normalized.hasSuffix(".\(expected)")
    }
}

extension ChatGPTWebSession: WKNavigationDelegate {
    /// The login webview has no chrome or address bar, so nothing else stops
    /// a redirect (compromised ad, malicious iframe, open redirect) from
    /// carrying the user to an untrusted domain inside what looks like the
    /// chatgpt.com sign-in flow.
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

extension ChatGPTWebSession: WKUIDelegate {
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
