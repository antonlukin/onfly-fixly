import SwiftUI
import AppKit

/// Manages a single, self-owned settings window hosting `SettingsView`.
/// Avoids the SwiftUI `Settings` scene, which is unreliable to open
/// programmatically from a menu-bar (`.accessory`) app.
@MainActor
final class SettingsWindowManager: NSObject, NSWindowDelegate {
    private var window: NSWindow?

    func show(controller: AppController) {
        if window == nil {
            let root = SettingsView()
                .environmentObject(controller)
                .environmentObject(controller.appState)
                .environmentObject(controller.modeStore)

            let hosting = NSHostingController(rootView: root)
            let win = NSWindow(contentViewController: hosting)
            win.title = "onfly-fixly Settings"
            win.styleMask = [.titled, .closable, .miniaturizable]
            win.isReleasedWhenClosed = false
            win.setContentSize(NSSize(width: 520, height: 472))
            win.center()
            win.delegate = self
            window = win
        }

        // Temporarily become a regular app so the window can reliably take focus.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        // Return to menu-bar-only mode (no Dock icon) when settings close.
        NSApp.setActivationPolicy(.accessory)
    }
}
