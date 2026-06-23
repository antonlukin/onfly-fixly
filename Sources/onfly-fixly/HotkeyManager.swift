import Foundation
import KeyboardShortcuts

/// Binds each mode's `KeyboardShortcuts.Name` to the pipeline. Re-binds when the
/// set of modes changes (added/removed) so new modes get live hotkeys.
@MainActor
final class HotkeyManager {
    private let pipeline: TextActionPipeline
    private let modeStore: ModeStore
    private var boundIDs: Set<String> = []

    init(pipeline: TextActionPipeline, modeStore: ModeStore) {
        self.pipeline = pipeline
        self.modeStore = modeStore
    }

    /// Register handlers for any modes not yet bound. KeyboardShortcuts persists
    /// the user-chosen key per name, so we only need to attach the action.
    func sync() {
        for mode in modeStore.modes where !boundIDs.contains(mode.id) {
            let id = mode.id
            KeyboardShortcuts.onKeyUp(for: KeyboardShortcuts.Name(id)) { [weak self] in
                self?.pipeline.run(modeID: id)
            }
            boundIDs.insert(id)
        }
    }
}
