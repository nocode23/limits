import Foundation
import Observation

/// Settings shared across every connected provider (Claude, ChatGPT, ...) —
/// they should all render in the same display style and poll on the same
/// cadence rather than drifting independently.
@Observable
@MainActor
final class AppSettings {
    var pollingIntervalMinutes: Double {
        didSet {
            guard pollingIntervalMinutes != oldValue else { return }
            UserDefaults.standard.set(pollingIntervalMinutes, forKey: Self.pollingIntervalKey)
            pollingIntervalChangeHandlers.forEach { $0() }
        }
    }

    private var pollingIntervalChangeHandlers: [() -> Void] = []

    /// Lets a poller restart itself immediately on a new interval, rather
    /// than finishing out however much of the old interval it already slept.
    func onPollingIntervalChange(_ handler: @escaping () -> Void) {
        pollingIntervalChangeHandlers.append(handler)
    }

    var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            guard menuBarDisplayMode != oldValue else { return }
            UserDefaults.standard.set(menuBarDisplayMode.rawValue, forKey: Self.menuBarDisplayModeKey)
        }
    }

    var displayStyle: DisplayStyle {
        didSet {
            guard displayStyle != oldValue else { return }
            UserDefaults.standard.set(displayStyle.rawValue, forKey: Self.displayStyleKey)
        }
    }

    private static let pollingIntervalKey = "pollingIntervalMinutes"
    private static let menuBarDisplayModeKey = "menuBarDisplayMode"
    private static let displayStyleKey = "displayStyle"

    init() {
        let storedInterval = UserDefaults.standard.double(forKey: Self.pollingIntervalKey)
        pollingIntervalMinutes = storedInterval > 0 ? storedInterval : 5
        let storedMode = UserDefaults.standard.string(forKey: Self.menuBarDisplayModeKey)
        menuBarDisplayMode = storedMode.flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .session
        let storedStyle = UserDefaults.standard.string(forKey: Self.displayStyleKey)
        displayStyle = storedStyle.flatMap(DisplayStyle.init(rawValue:)) ?? .hud
    }
}
