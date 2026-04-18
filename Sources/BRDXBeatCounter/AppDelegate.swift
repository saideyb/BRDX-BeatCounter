import AppKit
import SwiftUI

/// Keeps the app alive when the last window closes (so the menu bar item
/// can stay around even after the main window is closed).
final class AppDelegate: NSObject, NSApplicationDelegate {
    var statusBar: StatusBarController?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Only terminate if the menu-bar item is hidden too; otherwise the
        // user expects us to linger in the background.
        return !Preferences.shared.showMenuBarItem
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppLog.info("applicationDidFinishLaunching")
        Preferences.shared.applyActivationPolicy()
    }
}
