import SwiftUI
import WebKit

/// Thin wrapper that displays the single persistent WKWebView owned by
/// `ClaudeWebSession` — the login UI and the background usage fetches share
/// the exact same web view instance and session.
struct ClaudeWebView: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
