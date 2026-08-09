import Foundation

enum DisplayStyle: String, CaseIterable, Identifiable {
    case hud
    case timingTower
    case gaugeDial
    case pitBoard

    var id: String { rawValue }

    var label: String {
        switch self {
        case .hud: "HUD"
        case .timingTower: "TOWER"
        case .gaugeDial: "DIAL"
        case .pitBoard: "BOARD"
        }
    }
}
