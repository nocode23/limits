import SwiftUI

struct ClaudeLoginSheet: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Přihlášení do Claude")
                    .font(.headline)
                Spacer()
                Button("Zrušit") {
                    viewModel.cancelConnecting()
                }
            }
            .padding()

            ClaudeWebView(webView: viewModel.claudeWebSession.webView)
        }
        .frame(width: 480, height: 640)
    }
}
