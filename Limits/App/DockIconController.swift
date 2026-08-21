import AppKit

/// Mirrors the menu bar's level meter onto the dock icon via a custom
/// `NSDockTile.contentView`, so status is visible whether the user is
/// looking at the menu bar or the dock.
@MainActor
final class DockIconController {
    static let shared = DockIconController()

    private let contentView = DockIconStatusView()
    private var isInstalled = false

    private init() {}

    func update(_ state: MeterDisplayState) {
        let dockTile = NSApp.dockTile
        if !isInstalled {
            contentView.frame = NSRect(origin: .zero, size: dockTile.size)
            dockTile.contentView = contentView
            isInstalled = true
        }
        contentView.state = state
        dockTile.display()
    }
}
