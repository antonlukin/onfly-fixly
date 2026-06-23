# CLAUDE.md

Guidance for Claude Code (and other AI agents) working in this repository.

## What this is

**onfly-fixly** is a macOS menu-bar app (SwiftUI, no Dock icon). The user selects
text in any app, presses a global hotkey, and the selection is sent to the OpenAI
API and replaced in place with the corrected / translated / rewritten result.

It is a Swift Package (not an `.xcodeproj`) that builds an executable, which
`scripts/build_app.sh` wraps into a signed `.app` bundle.

## Build / test / run

```bash
swift build                  # compile
swift test                   # run unit tests
./scripts/build_app.sh       # build release + assemble dist/onfly-fixly.app (signed)
open dist/onfly-fixly.app    # launch
```

There is no `.xcodeproj`; do not create one unless asked. Prefer `swift build`
for quick checks and `build_app.sh` when you need a runnable bundle (the menu-bar
app needs a real bundle with `Info.plist` `LSUIElement`).

## Architecture (Sources/onfly-fixly/)

- `App.swift` — `@main`, `MenuBarExtra`, the dropdown menu.
- `AppController.swift` — wires together the long-lived objects; owns the
  settings window.
- `AppState.swift` — `idle / working / error` state machine + notifications.
- `Mode.swift` — `Mode` model and `ModeStore` (persisted in UserDefaults).
- `HotkeyManager.swift` — binds each mode's `KeyboardShortcuts.Name` to the pipeline.
- `TextActionPipeline.swift` — **the core**: snapshot clipboard → ⌘C → wait for
  `changeCount` → read selection → call API → ⌘V → restore clipboard.
- `PasteboardBridge.swift` — clipboard snapshot/restore, `changeCount` polling.
- `KeyEmulator.swift` — `CGEvent` ⌘C / ⌘V by virtual key code (layout-independent).
- `OpenAIClient.swift` — Chat Completions client + response parsing (unit-tested).
- `SecretStore.swift` — API key in `~/Library/Application Support/onfly-fixly/config.json` (chmod 600).
- `Permissions.swift` — Accessibility (`AXIsProcessTrusted`) check/prompt.
- `SettingsView.swift` / `SettingsWindowManager.swift` — native sidebar settings UI in a self-owned `NSWindow`.

## Critical gotchas — read before changing things

- **Not sandboxed, on purpose.** Posting synthetic keystrokes and reading other
  apps' selection do not work under App Sandbox. Do not add the sandbox entitlement.
- **Accessibility permission (TCC) is keyed on code identity.** Ad-hoc signatures
  change every rebuild, which resets the grant. `scripts/setup_signing.sh` creates
  a stable self-signed identity (`onfly-translate-dev`) so the grant survives
  rebuilds; `build_app.sh` uses it automatically. Changing the bundle id
  (`com.onfly.fixly`) requires re-granting Accessibility once.
- **Always restore the user's clipboard** on every exit path of the pipeline.
- **Wait on `changeCount`, never a fixed sleep**, to detect that ⌘C actually
  produced data (and to detect "nothing selected").
- **Strict prompts**: modes must instruct the model to return ONLY the edited
  text (no preamble/quotes). Edge whitespace is transferred from the original.
- **Settings open via a self-owned `NSWindow`** (`SettingsWindowManager`), not the
  SwiftUI `Settings` scene — the scene is unreliable to open from a menu-bar app.

## Conventions

- Swift, two-space-free / standard Swift style; keep `@MainActor` on UI/pipeline types.
- Match the surrounding code's comment density and naming.
- Add unit tests for pure logic (see `Tests/onfly-fixlyTests`); UI/automation
  paths are verified manually by running the app.

## Privacy note

Selected text is sent to the OpenAI API over the network. Keep this in mind for
any feature that changes what gets sent.
