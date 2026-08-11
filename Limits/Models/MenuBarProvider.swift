import Foundation

enum MenuBarProvider: String, CaseIterable, Identifiable {
    case claude
    case chatGPT

    var id: String { rawValue }

    var label: String {
        switch self {
        case .claude: "CLAUDE"
        case .chatGPT: "CHATGPT"
        }
    }
}
