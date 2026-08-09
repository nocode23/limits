import Foundation
import WebKit
import os

enum ChatGPTWebSessionError: Error {
    case invalidResult
    case timeout
}

/// Owns a single, persistent WKWebView for chatgpt.com — same approach as
/// `ClaudeWebSession`, but chatgpt.com's backend API authenticates with a
/// bearer access token rather than cookies alone. That token is fetched from
/// `/api/auth/session`, which OpenAI's own response explicitly warns is as
/// sensitive as a password. Both the token fetch and its use happen inside a
/// single `callAsyncJavaScript` call, so the raw token only ever exists
/// inside the web view's JS context — it never crosses into Swift code and
/// is never persisted anywhere.
@MainActor
final class ChatGPTWebSession: NSObject {
    let webView: WKWebView

    private let logger = Logger(subsystem: "com.nocode23.Limits", category: "ChatGPTWebSession")
    private var navigationContinuation: CheckedContinuation<Bool, Never>?
    private var loginObservation: NSKeyValueObservation?
    private var loginContinuation: CheckedContinuation<Void, Never>?

    private static let navigationTimeout: Duration = .seconds(20)
    private static let fetchTimeout: Duration = .seconds(20)

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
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
        return cookies.contains { $0.domain.contains("chatgpt.com") }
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
        loginObservation = nil
        loginContinuation?.resume()
        loginContinuation = nil
    }

    /// chatgpt.com is a single-page app: after a successful login it routes
    /// client-side, which never fires a `didFinish` navigation. Observing
    /// `url` via KVO catches that transition too.
    func waitUntilAuthenticated() async {
        if !isOnLoginPage { return }
        loginContinuation?.resume()
        loginContinuation = nil
        loginObservation = nil

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            loginContinuation = continuation
            loginObservation = webView.observe(\.url, options: [.new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    guard let self, self.loginContinuation != nil else { return }
                    guard !self.isOnLoginPage else { return }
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
                    let value = try await webView.callAsyncJavaScript(functionBody, contentWorld: .page)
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
        let chatGPTRecords = records.filter { $0.displayName.contains("chatgpt.com") || $0.displayName.contains("openai.com") }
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
}

extension ChatGPTWebSession: WKNavigationDelegate {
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
