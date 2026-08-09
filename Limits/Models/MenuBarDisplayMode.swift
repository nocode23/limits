import Foundation

enum MenuBarDisplayMode: String, CaseIterable, Identifiable {
    case session
    case weekly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .session: "5H"
        case .weekly: "TÝDEN"
        }
    }
}
