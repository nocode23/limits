import SwiftUI
import WebKit

/// Thin wrapper that displays a persistent WKWebView owned by a session
/// object (`ClaudeWebSession`, `ChatGPTWebSession`) — the login UI and the
/// background usage fetches share the exact same web view instance and
/// session, regardless of provider.
struct WebViewContainer: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
