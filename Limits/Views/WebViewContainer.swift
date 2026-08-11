import SwiftUI
import WebKit

/// Thin wrapper that displays a persistent WKWebView owned by a session
/// object (`ClaudeWebSession`, `ChatGPTWebSession`) — the login UI and the
/// background usage fetches share the exact same web view instance and
/// session, regardless of provider.
struct WebViewContainer: NSViewRepresentable {
    let webView: WKWebView
    @Binding var currentHost: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> WKWebView {
        context.coordinator.observe(webView)
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        context.coordinator.parent = self
    }

    /// Drives the login sheet's host indicator off the webview's actual
    /// current URL, so the user always has a real, tamper-proof signal of
    /// which domain they're about to enter credentials into.
    @MainActor
    final class Coordinator {
        var parent: WebViewContainer
        private var observation: NSKeyValueObservation?

        init(_ parent: WebViewContainer) {
            self.parent = parent
        }

        func observe(_ webView: WKWebView) {
            observation = webView.observe(\.url, options: [.initial, .new]) { [weak self] webView, _ in
                MainActor.assumeIsolated {
                    self?.parent.currentHost = webView.url?.host ?? "Loading secure sign-in…"
                }
            }
        }
    }
}
