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

    var menuBarProvider: MenuBarProvider {
        didSet {
            guard menuBarProvider != oldValue else { return }
            UserDefaults.standard.set(menuBarProvider.rawValue, forKey: Self.menuBarProviderKey)
        }
    }

    var displayStyle: DisplayStyle {
        didSet {
            guard displayStyle != oldValue else { return }
            UserDefaults.standard.set(displayStyle.rawValue, forKey: Self.displayStyleKey)
        }
    }

    /// Whether a signed-in session should be written to disk (surviving app
    /// relaunches, like a real browser) or kept in memory only and lost the
    /// moment the app quits. Defaults to true — matches the app's existing
    /// behavior for anyone upgrading from a version without this setting.
    var rememberSignIns: Bool {
        didSet {
            guard rememberSignIns != oldValue else { return }
            UserDefaults.standard.set(rememberSignIns, forKey: Self.rememberSignInsKey)
            rememberSignInsChangeHandlers.forEach { $0() }
        }
    }

    private var rememberSignInsChangeHandlers: [() -> Void] = []

    /// A running ClaudeWebSession/ChatGPTWebSession's WKWebView is bound to
    /// whichever website data store it was created with, so flipping this
    /// can't retroactively convert an already-open session — callers use
    /// this to react (e.g. sign out and wipe what's already on disk) rather
    /// than leaving stale persisted data sitting there unused.
    func onRememberSignInsChange(_ handler: @escaping () -> Void) {
        rememberSignInsChangeHandlers.append(handler)
    }

    private static let pollingIntervalKey = "pollingIntervalMinutes"
    private static let menuBarDisplayModeKey = "menuBarDisplayMode"
    private static let menuBarProviderKey = "menuBarProvider"
    private static let displayStyleKey = "displayStyle"
    private static let rememberSignInsKey = "rememberSignIns"

    init() {
        let storedInterval = UserDefaults.standard.double(forKey: Self.pollingIntervalKey)
        pollingIntervalMinutes = storedInterval > 0 ? storedInterval : 5
        let storedMode = UserDefaults.standard.string(forKey: Self.menuBarDisplayModeKey)
        menuBarDisplayMode = storedMode.flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .session
        let storedProvider = UserDefaults.standard.string(forKey: Self.menuBarProviderKey)
        menuBarProvider = storedProvider.flatMap(MenuBarProvider.init(rawValue:)) ?? .claude
        let storedStyle = UserDefaults.standard.string(forKey: Self.displayStyleKey)
        displayStyle = storedStyle.flatMap(DisplayStyle.init(rawValue:)) ?? .hud
        rememberSignIns = UserDefaults.standard.object(forKey: Self.rememberSignInsKey) == nil
            ? true
            : UserDefaults.standard.bool(forKey: Self.rememberSignInsKey)
    }
}
