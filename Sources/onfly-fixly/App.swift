import SwiftUI
import AppKit
import KeyboardShortcuts

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu-bar accessory: no Dock icon, no main window.
        NSApp.setActivationPolicy(.accessory)
        // Register this binary with TCC and prompt if Accessibility isn't granted
        // yet. This must run from the live process so the *current* code identity
        // is the one added to the Accessibility list.
        if !Permissions.isAccessibilityTrusted {
            Permissions.requestAccessibility()
        }
    }
}

@main
struct OnflyFixlyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var controller = AppController()

    var body: some Scene {
        MenuBarExtra {
            MenuContent()
                .environmentObject(controller)
                .environmentObject(controller.appState)
                .environmentObject(controller.modeStore)
        } label: {
            Image(systemName: controller.appState.menuBarSymbol)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The dropdown shown when clicking the menu-bar icon.
struct MenuContent: View {
    @EnvironmentObject var controller: AppController
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var modeStore: ModeStore

    var body: some View {
        Text(appState.statusText)

        Divider()

        Section("Modes (use the hotkey while text is selected)") {
            ForEach(modeStore.modes) { mode in
                Text(menuLine(for: mode))
            }
        }

        Divider()

        Button("Settings…") {
            controller.openSettings()
        }
        .keyboardShortcut(",", modifiers: .command)

        Button("Quit onfly-fixly") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }

    /// "Fix — ⌘⌥F" or "Fix — no hotkey" so the menu doubles as a cheat-sheet.
    private func menuLine(for mode: Mode) -> String {
        if let shortcut = KeyboardShortcuts.getShortcut(for: mode.shortcutName) {
            return "\(mode.name) — \(shortcut)"
        }
        return "\(mode.name) — no hotkey"
    }
}
