import SwiftUI

struct ClaudeLoginSheet: View {
    let viewModel: UsageViewModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sign in to Claude")
                    .font(.headline)
                Spacer()
                Button("Cancel") {
                    viewModel.cancelConnecting()
                }
            }
            .padding()

            WebViewContainer(webView: viewModel.claudeWebSession.webView)
        }
        .frame(width: 480, height: 640)
    }
}
