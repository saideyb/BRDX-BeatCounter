import AppKit
import SwiftUI
import Combine

/// Persistent user preferences. Observable so UI + status bar can react live.
@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private let defaults = UserDefaults.standard
    private let showDockKey = "brdx.showDockIcon"
    private let showMenuBarKey = "brdx.showMenuBarItem"
    private let menuBarShowNumberKey = "brdx.menuBarShowNumber"

    @Published var showDockIcon: Bool {
        didSet {
            defaults.set(showDockIcon, forKey: showDockKey)
            applyActivationPolicy()
        }
    }

    @Published var showMenuBarItem: Bool {
        didSet {
            defaults.set(showMenuBarItem, forKey: showMenuBarKey)
            NotificationCenter.default.post(name: .menuBarVisibilityChanged, object: nil)
        }
    }

    /// Whether the status bar button shows the next number as text next to the icon.
    @Published var menuBarShowNumber: Bool {
        didSet { defaults.set(menuBarShowNumber, forKey: menuBarShowNumberKey) }
    }

    private init() {
        // Defaults: dock on, menu bar on, number in menu bar on.
        if defaults.object(forKey: showDockKey) == nil { defaults.set(true, forKey: showDockKey) }
        if defaults.object(forKey: showMenuBarKey) == nil { defaults.set(true, forKey: showMenuBarKey) }
        if defaults.object(forKey: menuBarShowNumberKey) == nil { defaults.set(true, forKey: menuBarShowNumberKey) }
        self.showDockIcon = defaults.bool(forKey: showDockKey)
        self.showMenuBarItem = defaults.bool(forKey: showMenuBarKey)
        self.menuBarShowNumber = defaults.bool(forKey: menuBarShowNumberKey)
    }

    /// Apply the current dock setting. `.regular` shows dock icon + menu bar;
    /// `.accessory` hides from dock and app-switcher (menu bar only).
    func applyActivationPolicy() {
        let policy: NSApplication.ActivationPolicy = showDockIcon ? .regular : .accessory
        NSApp.setActivationPolicy(policy)
        AppLog.info("ActivationPolicy set to \(showDockIcon ? ".regular (dock visible)" : ".accessory (menu bar only)")")
    }
}

extension Notification.Name {
    static let menuBarVisibilityChanged = Notification.Name("brdx.menuBarVisibilityChanged")
}
