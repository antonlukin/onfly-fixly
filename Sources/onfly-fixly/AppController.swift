import SwiftUI

/// Owns and wires together the app's long-lived objects. Created once and held
/// by the SwiftUI `App`.
@MainActor
final class AppController: ObservableObject {
    let appState: AppState
    let modeStore: ModeStore
    let pipeline: TextActionPipeline
    let hotkeys: HotkeyManager
    private let settingsWindow = SettingsWindowManager()

    init() {
        let appState = AppState()
        let modeStore = ModeStore()
        let pipeline = TextActionPipeline(appState: appState, modeStore: modeStore)
        let hotkeys = HotkeyManager(pipeline: pipeline, modeStore: modeStore)

        self.appState = appState
        self.modeStore = modeStore
        self.pipeline = pipeline
        self.hotkeys = hotkeys

        hotkeys.sync()
    }

    /// Re-bind hotkeys after the modes list changes.
    func refreshHotkeys() {
        hotkeys.sync()
    }

    /// Open (or focus) the settings window.
    func openSettings() {
        settingsWindow.show(controller: self)
    }
}
