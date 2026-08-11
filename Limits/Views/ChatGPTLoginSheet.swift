import SwiftUI

struct ChatGPTLoginSheet: View {
    let viewModel: ChatGPTViewModel
    @State private var currentHost = "chatgpt.com"

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sign in to ChatGPT")
                    .font(.headline)
                Spacer()
                Button("Cancel") {
                    viewModel.cancelConnecting()
                }
            }
            .padding()

            // Anti-phishing signal: the webview itself has no chrome or
            // address bar, so this is the only way to see what domain a
            // redirect (e.g. an SSO hop) actually landed on.
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                Text(currentHost)
            }
            .font(.caption)
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 8)

            WebViewContainer(webView: viewModel.chatGPTWebSession.webView, currentHost: $currentHost)
        }
        .frame(width: 480, height: 640)
    }
}
