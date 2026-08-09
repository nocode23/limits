import SwiftUI

struct ChatGPTLoginSheet: View {
    let viewModel: ChatGPTViewModel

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

            WebViewContainer(webView: viewModel.chatGPTWebSession.webView)
        }
        .frame(width: 480, height: 640)
    }
}
