# onfly-fixly

A macOS menu-bar app: select text in **any** app, press a hotkey, and the
selection is sent to the OpenAI (ChatGPT) API and **replaced in place** with the
result — corrected, translated, or rewritten.

Multiple hotkeys, each bound to its own prompt ("modes"). Works across native,
Electron, and web apps because it captures the selection through the clipboard
(simulated ⌘C / ⌘V) and always restores your original clipboard afterwards.

## Requirements

- macOS 13 (Ventura) or later
- Xcode 15+ / Swift 5.9+ toolchain
- An OpenAI API key

## Build & run

```bash
# (Optional, recommended) create a stable local signing identity once, so the
# Accessibility permission survives rebuilds. See "Permissions & rebuilds" below.
./scripts/setup_signing.sh

# Build a runnable .app bundle into ./dist
./scripts/build_app.sh release
open dist/onfly-fixly.app

# Or develop directly
swift build
swift test
```

The app has no Dock icon — look for the I-beam icon in the menu bar.

## First-run setup

1. Open **Settings…** from the menu-bar icon (or ⌘,).
2. **General → OpenAI**: paste your API key and pick a default model
   (e.g. `gpt-5.4-mini` for fast/cheap, or `gpt-5.4` for quality; "Custom…" lets
   you type any model id). The key is stored in an owner-only (chmod 600) file at
   `~/Library/Application Support/onfly-fixly/config.json`. (See *Where the
   key is stored* below for the rationale and how to switch to the Keychain.)
3. **General → Permissions**: grant **Accessibility**
   (System Settings → Privacy & Security → Accessibility). This is required to
   read your selection and paste the result. **Relaunch the app** after granting.
4. **Modes**: assign a hotkey to each mode with the recorder. Defaults:
   - **Fix** — grammar/spelling/punctuation, same language
   - **Translate** — EN↔RU
   - **Rewrite** — clearer phrasing, same language

   Add your own modes with the **+** button; each has its own prompt, hotkey, and
   optional model override.

## How it works (pipeline)

On a mode hotkey: guard against re-entry → snapshot your clipboard → simulate ⌘C
→ wait for the clipboard to actually change (`changeCount`, not a fixed sleep) →
read the selection → call the model (menu-bar icon shows progress) → put the
result on the clipboard → simulate ⌘V → restore your original clipboard.

If nothing is selected, the network fails/times out, or the key/permission is
missing, the run aborts gracefully and your clipboard is left untouched.

## Permissions & rebuilds

The app needs **Accessibility** permission to read your selection and paste the
result. macOS ties that grant to the app's code-signing identity. A locally,
ad-hoc-signed app gets a *new* identity on every rebuild, so the grant is reset
each time you rebuild — annoying during development.

`scripts/setup_signing.sh` fixes this by creating a stable, self-signed
code-signing identity in a dedicated keychain (it does **not** need your login
keychain password). After running it once, `build_app.sh` signs every build with
the same identity, so you only grant Accessibility a single time.

The app is intentionally **not** sandboxed — posting synthetic keystrokes and
reading other apps' selection do not work under App Sandbox.

## Where the key is stored

The API key lives in `~/Library/Application Support/onfly-fixly/config.json`
with `0600` permissions (readable only by your user). This is intentional: the
app is locally built and ad-hoc signed, so its code identity changes on every
rebuild — the macOS Keychain would prompt for access on each new build without a
real security benefit for a single-user utility. The trade-off is that the key
sits in plaintext on disk (so it is included in unencrypted file backups).

If you sign with a stable Developer ID, swap `SecretStore` for a Keychain-backed
implementation behind the same API (`setAPIKey` / `apiKey` / `hasAPIKey` /
`deleteAPIKey`) and the prompts disappear permanently.

## Releasing a notarized build

For a binary that opens on other Macs without Gatekeeper warnings it must be
signed with a **Developer ID Application** certificate and **notarized** by Apple.
This requires a paid [Apple Developer Program](https://developer.apple.com/programs/)
membership.

One-time setup:

1. Create a *Developer ID Application* certificate (Xcode → Settings → Accounts →
   Manage Certificates, or the Apple Developer portal) and confirm it:
   ```bash
   security find-identity -v -p codesigning | grep "Developer ID Application"
   ```
2. Store notarization credentials in a keychain profile (use an
   [app-specific password](https://support.apple.com/102654)):
   ```bash
   xcrun notarytool store-credentials onfly-fixly \
     --apple-id "you@example.com" --team-id "TEAMID" --password "app-specific-password"
   ```

Cut a release:

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="onfly-fixly" \
./scripts/release.sh
```

This builds with Hardened Runtime, signs, notarizes, staples the ticket, and
writes `dist/onfly-fixly-<version>.zip`. Distribute it via **GitHub Releases**
(attach the `.zip` to a tag, e.g. `v0.1.0`) — do not commit binaries to the repo.

> Without a Developer ID certificate, `build_app.sh` falls back to the local
> self-signed identity (or ad-hoc). Those builds run on *your* machine but other
> users will hit a Gatekeeper block, so they are not suitable for distribution.

The app is intentionally **not** sandboxed: posting synthetic keystrokes and
reading the selection from arbitrary apps does not work under App Sandbox.

## Layout

```
Sources/onfly-fixly/
  App.swift                # @main, MenuBarExtra + Settings scene
  AppController.swift      # wires state/pipeline/hotkeys together
  AppState.swift           # status machine + notifications
  Mode.swift               # Mode model + ModeStore (UserDefaults)
  HotkeyManager.swift      # binds KeyboardShortcuts -> pipeline
  TextActionPipeline.swift # the copy → API → paste → restore core
  PasteboardBridge.swift   # clipboard snapshot/restore, changeCount wait
  KeyEmulator.swift        # CGEvent ⌘C / ⌘V (layout-independent)
  OpenAIClient.swift       # chat/completions client + parsing
  SecretStore.swift        # API key in a chmod-600 config file
  Permissions.swift        # Accessibility check/prompt
  SettingsView.swift       # General + Modes settings UI
Tests/                     # parsing + whitespace-transfer unit tests
Resources/Info.plist       # LSUIElement (agent app)
scripts/build_app.sh       # assemble + sign .app
scripts/setup_signing.sh   # one-time stable self-signed identity (local dev)
scripts/release.sh         # Developer ID sign + notarize + staple → versioned .zip
```

## Privacy

The text you select and run through a mode is sent to the OpenAI API over the
network. Nothing else leaves your machine; your API key stays in a local file and
your clipboard is restored after each run. Don't run modes over text you aren't
comfortable sending to OpenAI.

## Contributing

Issues and pull requests are welcome. Please run `swift test` before submitting,
keep changes focused, and match the surrounding code style. See `CLAUDE.md` for an
architecture overview and the project's key invariants.

## License

[MIT](LICENSE) © Anton Lukin
