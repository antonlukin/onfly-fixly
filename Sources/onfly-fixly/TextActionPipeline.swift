import AppKit

/// Orchestrates: guard → save clipboard → ⌘C → wait → read → call API →
/// write result → ⌘V → restore clipboard. The user's clipboard is always
/// restored, on every exit path.
@MainActor
final class TextActionPipeline {
    private let appState: AppState
    private let modeStore: ModeStore

    /// How long to wait for ⌘C to populate the pasteboard before assuming
    /// nothing is selected.
    private let copyTimeout: TimeInterval = 0.4
    /// How long to wait for ⌘V to consume the pasteboard before restoring.
    private let pasteTimeout: TimeInterval = 0.3

    init(appState: AppState, modeStore: ModeStore) {
        self.appState = appState
        self.modeStore = modeStore
    }

    func run(modeID: String) {
        guard !appState.isWorking else { return } // guard against re-entry
        guard let mode = modeStore.mode(withID: modeID) else { return }

        guard Permissions.isAccessibilityTrusted else {
            Permissions.requestAccessibility()
            appState.flashError("Accessibility permission is required.")
            return
        }
        guard let apiKey = SecretStore.apiKey(), !apiKey.isEmpty else {
            appState.flashError("Set your OpenAI API key in Settings.")
            return
        }

        Task { await execute(mode: mode, apiKey: apiKey) }
    }

    private func execute(mode: Mode, apiKey: String) async {
        // 1. Snapshot the user's clipboard so we can restore it later.
        let snapshot = PasteboardBridge.snapshot()
        let beforeCopy = PasteboardBridge.changeCount

        // 2. Simulate ⌘C and wait for the pasteboard to actually change.
        KeyEmulator.postCopy()
        let copied = await PasteboardBridge.waitForChange(after: beforeCopy, timeout: copyTimeout)

        guard copied, let selected = PasteboardBridge.readString(),
              !selected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            PasteboardBridge.restore(snapshot)
            appState.flashError("No text selected.")
            return
        }

        // 3. Call the model (with feedback in the menu bar the whole time).
        appState.status = .working(modeName: mode.name)
        defer { if appState.isWorking { appState.status = .idle } }

        let client = OpenAIClient(apiKey: apiKey)
        let model = modeStore.effectiveModel(for: mode)

        let corrected: String
        do {
            let raw = try await client.correct(text: selected,
                                               systemPrompt: mode.systemPrompt,
                                               model: model)
            corrected = Self.transferEdgeWhitespace(from: selected, to: raw)
        } catch {
            PasteboardBridge.restore(snapshot)
            appState.flashError((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            return
        }

        // 4. Put the result on the pasteboard and paste it over the selection.
        let beforePaste = PasteboardBridge.changeCount
        PasteboardBridge.writeTransientString(corrected)
        KeyEmulator.postPaste()

        // 5. Wait for the paste to be consumed, then restore the user's clipboard.
        //    (beforePaste != current already because we just wrote; we wait a
        //    short, bounded time to let the target app read the pasteboard.)
        _ = beforePaste
        try? await Task.sleep(nanoseconds: UInt64(0.12 * 1_000_000_000))
        await waitForPasteToSettle()
        PasteboardBridge.restore(snapshot)

        appState.status = .idle
    }

    /// Give the frontmost app a brief, bounded window to read the pasteboard
    /// after ⌘V before we overwrite it with the restored clipboard.
    private func waitForPasteToSettle() async {
        let deadline = Date().addingTimeInterval(pasteTimeout)
        while Date() < deadline {
            try? await Task.sleep(nanoseconds: UInt64(0.03 * 1_000_000_000))
        }
    }

    /// Models tend to trim surrounding whitespace; carry the original leading and
    /// trailing whitespace over so the pasted text fits the original selection.
    nonisolated static func transferEdgeWhitespace(from original: String, to corrected: String) -> String {
        let leading = original.prefix { $0.isWhitespace }
        let trailing = String(original.reversed().prefix { $0.isWhitespace }.reversed())
        let core = corrected.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(leading) + core + trailing
    }
}
